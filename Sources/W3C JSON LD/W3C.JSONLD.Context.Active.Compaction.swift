import W3C

extension W3C.JSONLD.Context.Active {

    struct Compaction {

        var loader: W3C.JSONLD.Context.Loader

        var arrays = W3C.JSONLD.Arrays.compacted

        var inverses: [W3C.JSONLD.Context.Active: Inverse] = [:]
    }
}

extension W3C.JSONLD.Context.Active.Compaction {

    mutating func inverse(of active: W3C.JSONLD.Context.Active) -> W3C.JSONLD.Context.Active.Inverse {
        if let known = inverses[active] { return known }
        let made = active.inverse
        inverses[active] = made
        return made
    }
}

extension W3C.JSONLD.Context.Active {

    private func name(
        _ iri: String,
        value: IETF.RFC.`8259`.Value? = nil,
        isVocabulary: Bool = true,
        isReverse: Bool = false,
        _ compaction: inout Compaction
    ) -> String {
        compact(iri, value: value, isVocabulary: isVocabulary, isReverse: isReverse, compaction.inverse(of: self))
    }

    private func check(_ compacted: String, of iri: String) throws(W3C.JSONLD.Error) {
        guard compacted == iri, terms[iri] == nil else { return }
        guard let colon = iri.firstIndex(of: ":"), !iri[iri.index(after: colon)...].hasPrefix("//") else { return }
        guard terms[String(iri[..<colon])]?.isPrefix != true else { throw .keyword("@id") }
    }

    private func compacting(
        value element: IETF.RFC.`8259`.Object,
        property: String?,
        _ compaction: inout Compaction
    ) throws(W3C.JSONLD.Error) -> IETF.RFC.`8259`.Value {
        let term = property.flatMap { terms[$0] }
        let containers = term?.containers ?? []
        let tag = term?.nulls.contains("@language") == true ? nil : term?.language ?? language
        let written = term?.nulls.contains("@direction") == true ? nil : term?.direction ?? direction
        var result = element
        if let id = element["@id"]?.string, element.keys.allSatisfy({ $0 == "@id" || $0 == "@index" }) {
            if element["@index"] == nil || containers.contains("@index") {
                if term?.type == "@id" {
                    return .string(name(id, isVocabulary: false, &compaction))
                }
                if term?.type == "@vocab" {
                    return .string(name(id, &compaction))
                }
            }
        } else if let value = element["@value"] {
            let indexed = element["@index"] != nil && !containers.contains("@index")
            if let type = element["@type"]?.string, type == term?.type {
                if !indexed { return value }
            } else if term?.type == "@none" || element["@type"] != nil {
                result = element
            } else if value.string == nil {
                if !indexed { return value }
            } else {
                let sameLanguage = element["@language"]?.string?.lowercased() == tag?.value.lowercased()
                let sameDirection = element["@direction"]?.string == written?.text
                if sameLanguage, sameDirection, !indexed { return value }
            }
        }
        var members: [(key: String, value: IETF.RFC.`8259`.Value)] = []
        for (key, value) in result {
            if key == "@index", containers.contains("@index") { continue }
            var compacted = value
            if key == "@type", value.string != "@json" || term?.type != "@json" {
                let types = W3C.JSONLD.elements(value).map { element in
                    element.string.map { IETF.RFC.`8259`.Value.string(name($0, &compaction)) } ?? element
                }
                compacted = value.array == nil ? types.first ?? value : W3C.JSONLD.array(types)
            } else if key == "@id", let id = value.string {
                compacted = .string(name(id, isVocabulary: false, &compaction))
            }
            members.append((key: name(key, &compaction), value: compacted))
        }
        return W3C.JSONLD.object(members)
    }

    func compacting(
        _ element: IETF.RFC.`8259`.Value,
        property: String?,
        _ compaction: inout Compaction
    ) throws(W3C.JSONLD.Error) -> IETF.RFC.`8259`.Value {
        var active = self
        let types = self
        switch element {
        case .null, .bool, .number, .string:
            return element

        case .array(let array):
            var result: [IETF.RFC.`8259`.Value] = []
            for item in array {
                let compacted = try compacting(item, property: property, &compaction)
                if !compacted.isNull { result.append(compacted) }
            }
            let containers = property.flatMap { terms[$0] }?.containers ?? []
            if compaction.arrays == .compacted, result.count == 1, property != "@graph", property != "@set", !containers.contains("@list"),
                !containers.contains("@set"), let only = result.first
            {
                return only
            }
            return W3C.JSONLD.array(result)

        case .object(let object):
            if let earlier = previous.first, object["@value"] == nil, object.keys != ["@id"] {
                active = earlier
            }
            if let property, let term = types.terms[property] {
                active = try active.scoped(term, loader: compaction.loader)
            }
            if object["@value"] != nil || object["@id"] != nil {
                let isJSON = property.flatMap { active.terms[$0] }?.type == "@json"
                let compacted = try active.compacting(value: object, property: property, &compaction)
                if compacted.object == nil || isJSON { return compacted }
                if object["@value"] != nil { return compacted }
            }
            if let list = object["@list"], let property, active.terms[property]?.containers.contains("@list") == true {
                return try active.compacting(list, property: property, &compaction)
            }
            if let type = object["@type"] {
                let names = W3C.JSONLD.elements(type).compactMap({ $0.string }).map { active.name($0, &compaction) }
                let scopes = active
                for name in names.sorted() {
                    if let term = scopes.terms[name], term.context != nil {
                        active = try active.scoped(
                            term,
                            loader: compaction.loader,
                            overridesProtected: false,
                            propagates: false
                        )
                    }
                }
            }
            var result = IETF.RFC.`8259`.Object()
            for (key, value) in object {
                try active.compacting(member: key, value, property: property, types: types, into: &result, &compaction)
            }
            return .object(result)
        }
    }

    private func compacting(
        member key: String,
        _ value: IETF.RFC.`8259`.Value,
        property: String?,
        types: Self,
        into result: inout IETF.RFC.`8259`.Object,
        _ compaction: inout Compaction
    ) throws(W3C.JSONLD.Error) {
        switch key {
        case "@id":
            guard let id = value.string else { return }
            let compacted = name(id, isVocabulary: false, &compaction)
            try check(compacted, of: id)
            result[name(key, &compaction)] = .string(compacted)

        case "@type":
            let compacted = W3C.JSONLD.elements(value).map { element in
                element.string.map { IETF.RFC.`8259`.Value.string(types.name($0, &compaction)) } ?? element
            }
            let alias = name(key, &compaction)
            let asArray =
                terms[alias]?.containers.contains("@set") == true || compacted.count != 1 || compaction.arrays == .kept
            if asArray {
                result[alias] = W3C.JSONLD.array(compacted)
            } else {
                result[alias] = compacted.first
            }

        case "@reverse":
            let compacted = try compacting(value, property: "@reverse", &compaction)
            guard let members = compacted.object else { return }
            var remaining = IETF.RFC.`8259`.Object()
            for (property, items) in members {
                if let term = terms[property], term.reverse != nil {
                    W3C.JSONLD.add(items, to: &result, at: property, asArray: term.containers.contains("@set") || compaction.arrays == .kept)
                } else {
                    remaining[property] = items
                }
            }
            if !remaining.isEmpty {
                result[name(key, &compaction)] = .object(remaining)
            }

        case "@preserve":
            return

        case "@index" where property.flatMap({ terms[$0] })?.containers.contains("@index") == true:
            return

        case "@direction", "@index", "@language", "@value":
            result[name(key, &compaction)] = value

        default:
            let items = W3C.JSONLD.elements(value)
            let isReverse = property == "@reverse"
            if items.isEmpty {
                let itemProperty = name(key, value: value, isReverse: isReverse, &compaction)
                var nest = try nested(itemProperty, result)
                W3C.JSONLD.add(W3C.JSONLD.array([]), to: &nest.members, at: itemProperty)
                store(nest, into: &result)
            }
            for item in items {
                let itemProperty = name(key, value: item, isReverse: isReverse, &compaction)
                var nest = try nested(itemProperty, result)
                try check(itemProperty, of: key)
                try compacting(item: item, at: itemProperty, into: &nest.members, &compaction)
                store(nest, into: &result)
            }
        }
    }

    private struct Nest {

        var key: String?

        var members: IETF.RFC.`8259`.Object
    }

    private func nested(_ property: String, _ result: IETF.RFC.`8259`.Object) throws(W3C.JSONLD.Error) -> Nest {
        guard let key = terms[property]?.nest else { return Nest(key: nil, members: result) }
        guard key == "@nest" || expand(key, at: .vocabulary) == "@nest" else { throw .keyword("@nest") }
        return Nest(key: key, members: result[key]?.object ?? IETF.RFC.`8259`.Object())
    }

    private func store(_ nest: Nest, into result: inout IETF.RFC.`8259`.Object) {
        if let key = nest.key {
            result[key] = .object(nest.members)
        } else {
            result = nest.members
        }
    }

    private func compacting(
        item: IETF.RFC.`8259`.Value,
        at property: String,
        into result: inout IETF.RFC.`8259`.Object,
        _ compaction: inout Compaction
    ) throws(W3C.JSONLD.Error) {
        let term = terms[property]
        let containers = term?.containers ?? []
        let asArray =
            containers.contains("@set") || property == "@graph" || property == "@list" || compaction.arrays == .kept
        let isList = W3C.JSONLD.isList(item)
        let isGraph = W3C.JSONLD.isGraph(item)
        let inner = item["@list"] ?? (isGraph ? item["@graph"] : nil) ?? item
        var compacted = try compacting(inner, property: property, &compaction)
        if isList {
            compacted = W3C.JSONLD.array(W3C.JSONLD.elements(compacted))
            if !containers.contains("@list") {
                var wrapper = IETF.RFC.`8259`.Object([(key: name("@list", &compaction), value: compacted)])
                if let index = item["@index"] {
                    wrapper[name("@index", &compaction)] = index
                }
                W3C.JSONLD.add(.object(wrapper), to: &result, at: property, asArray: asArray)
            } else {
                result[property] = compacted
            }
        } else if isGraph {
            if containers.contains("@graph"), containers.contains("@id") {
                var map = result[property]?.object ?? IETF.RFC.`8259`.Object()
                let id = item["@id"]?.string
                let key = name(id ?? "@none", isVocabulary: id == nil, &compaction)
                W3C.JSONLD.add(compacted, to: &map, at: key, asArray: containers.contains("@set"))
                result[property] = .object(map)
            } else if containers.contains("@graph"), containers.contains("@index"), item["@id"] == nil {
                var map = result[property]?.object ?? IETF.RFC.`8259`.Object()
                let key = item["@index"]?.string ?? name("@none", &compaction)
                W3C.JSONLD.add(compacted, to: &map, at: key, asArray: containers.contains("@set"))
                result[property] = .object(map)
            } else if containers.contains("@graph"), item["@id"] == nil, !containers.contains("@index") {
                if let values = compacted.array, values.count > 1 {
                    compacted = W3C.JSONLD.object([(key: name("@included", &compaction), value: compacted)])
                }
                W3C.JSONLD.add(compacted, to: &result, at: property, asArray: asArray)
            } else {
                var wrapper = IETF.RFC.`8259`.Object([(key: name("@graph", &compaction), value: compacted)])
                if let id = item["@id"]?.string {
                    wrapper[name("@id", &compaction)] = .string(name(id, isVocabulary: false, &compaction))
                }
                if let index = item["@index"] {
                    wrapper[name("@index", &compaction)] = index
                }
                W3C.JSONLD.add(.object(wrapper), to: &result, at: property, asArray: asArray)
            }
        } else if !containers.isDisjoint(with: ["@language", "@index", "@id", "@type"]), !containers.contains("@graph") {
            var map = result[property]?.object ?? IETF.RFC.`8259`.Object()
            let kind =
                containers.contains("@language")
                ? "@language" : containers.contains("@index") ? "@index" : containers.contains("@id") ? "@id" : "@type"
            var containerKey = name(kind, &compaction)
            let indexKey = term?.index ?? "@index"
            var key: String?
            if containers.contains("@language"), item["@value"] != nil {
                compacted = item["@value"] ?? compacted
                key = item["@language"]?.string
            } else if containers.contains("@index"), indexKey == "@index" {
                key = item["@index"]?.string
            } else if containers.contains("@index") || containers.contains("@type") {
                if containers.contains("@index") {
                    containerKey = name(expand(indexKey, at: .vocabulary) ?? indexKey, &compaction)
                    if compacted[containerKey] == nil { containerKey = indexKey }
                }
                if var members = compacted.object, let value = members[containerKey] {
                    var values = W3C.JSONLD.elements(value)
                    if let first = values.first?.string {
                        key = first
                        values.removeFirst()
                        if values.isEmpty {
                            members[containerKey] = nil
                        } else {
                            members[containerKey] = values.count == 1 ? values.first : W3C.JSONLD.array(values)
                        }
                    }
                    compacted = .object(members)
                    if containers.contains("@type"), members.count == 1, let only = members.keys.first,
                        expand(only, at: .vocabulary) == "@id", let id = item["@id"]
                    {
                        compacted = try compacting(
                            W3C.JSONLD.object([(key: "@id", value: id)]),
                            property: property,
                            &compaction
                        )
                    }
                }
            } else if var members = compacted.object {
                key = members[containerKey]?.string
                members[containerKey] = nil
                compacted = .object(members)
            }
            let mapKey = key ?? name("@none", &compaction)
            W3C.JSONLD.add(compacted, to: &map, at: mapKey, asArray: containers.contains("@set"))
            result[property] = .object(map)
        } else {
            W3C.JSONLD.add(compacted, to: &result, at: property, asArray: asArray)
        }
    }
}
