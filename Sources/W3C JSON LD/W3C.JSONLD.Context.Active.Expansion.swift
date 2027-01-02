import W3C

extension W3C.JSONLD.Context.Active {

    func scoped(
        _ term: W3C.JSONLD.Context.Term?,
        loader: W3C.JSONLD.Context.Loader,
        overridesProtected: Bool = true,
        propagates: Bool = true
    ) throws(W3C.JSONLD.Error) -> Self {
        guard let term, let context = term.context else { return self }
        var processing = Processing(loader: loader, location: term.location)
        processing.overridesProtected = overridesProtected
        processing.propagates = propagates
        return try applying(context, processing)
    }

    func expanding(
        _ element: IETF.RFC.`8259`.Value,
        property: String?,
        loader: W3C.JSONLD.Context.Loader,
        fromMap: Bool = false
    ) throws(W3C.JSONLD.Error) -> IETF.RFC.`8259`.Value {
        let term = property.flatMap { terms[$0] }
        switch element {
        case .null:
            return .null

        case .bool, .number, .string:
            guard let property, property != "@graph" else { return .null }
            return try scoped(term, loader: loader).expanding(scalar: element, property: property)

        case .array(let array):
            var result: [IETF.RFC.`8259`.Value] = []
            for item in array {
                var expanded = try expanding(item, property: property, loader: loader, fromMap: fromMap)
                if term?.containers.contains("@list") == true, expanded.array != nil {
                    expanded = W3C.JSONLD.object([(key: "@list", value: expanded)])
                }
                if !expanded.isNull {
                    result += W3C.JSONLD.elements(expanded)
                }
            }
            return W3C.JSONLD.array(result)

        case .object(let object):
            return try expanding(object: object, property: property, loader: loader, fromMap: fromMap)
        }
    }

    private func expanding(scalar: IETF.RFC.`8259`.Value, property: String) -> IETF.RFC.`8259`.Value {
        let term = terms[property]
        if case .string(let string) = scalar {
            if term?.type == "@id" {
                return W3C.JSONLD.object([(key: "@id", value: expand(string, at: .document).map(IETF.RFC.`8259`.Value.string) ?? .null)])
            }
            if term?.type == "@vocab" {
                let iri: String? =
                    if let known = terms[string] { known.id } else {
                        expand(string, at: .vocabulary).map(resolve)
                    }
                return W3C.JSONLD.object([(key: "@id", value: iri.map(IETF.RFC.`8259`.Value.string) ?? .null)])
            }
        }
        var members: [(key: String, value: IETF.RFC.`8259`.Value)] = [(key: "@value", value: scalar)]
        if let type = term?.type, !["@id", "@vocab", "@none"].contains(type) {
            members.append((key: "@type", value: .string(type)))
        } else if case .string = scalar {
            let tag = term?.nulls.contains("@language") == true ? nil : term?.language ?? language
            if let tag {
                members.append((key: "@language", value: .string(tag.value)))
            }
            let written = term?.nulls.contains("@direction") == true ? nil : term?.direction ?? direction
            if let written {
                members.append((key: "@direction", value: .string(written.text)))
            }
        }
        return W3C.JSONLD.object(members)
    }

    private struct Reading {

        var result = IETF.RFC.`8259`.Object()

        var active: W3C.JSONLD.Context.Active

        var types: W3C.JSONLD.Context.Active

        var property: String?

        var isJSON: Bool

        var loader: W3C.JSONLD.Context.Loader
    }

    private func expanding(
        object: IETF.RFC.`8259`.Object,
        property: String?,
        loader: W3C.JSONLD.Context.Loader,
        fromMap: Bool
    ) throws(W3C.JSONLD.Error) -> IETF.RFC.`8259`.Value {
        var active = self
        if let earlier = previous.first, !fromMap {
            let keys = object.keys.map { expand($0, at: .vocabulary) }
            if !keys.contains("@value"), keys != ["@id"] {
                active = earlier
            }
        }
        if let property, let term = terms[property] {
            active = try active.scoped(term, loader: loader)
        }
        if let local = object["@context"] {
            active = try active.applying(
                try W3C.JSONLD.Context(local),
                Processing(loader: loader, location: active.location)
            )
        }
        let types = active
        var isJSON = false
        var seen = false
        for key in object.keys.sorted() where types.expand(key, at: .vocabulary) == "@type" {
            guard let value = object[key] else { continue }
            let names = W3C.JSONLD.elements(value).compactMap({ $0.string })
            for name in names.sorted() {
                if let term = types.terms[name], term.context != nil {
                    active = try active.scoped(term, loader: loader, overridesProtected: false, propagates: false)
                }
            }
            if !seen {
                seen = true
                isJSON = names.last.flatMap { active.expand($0, at: .vocabulary) } == "@json"
            }
        }
        var reading = Reading(active: active, types: types, property: property, isJSON: isJSON, loader: loader)
        try Self.read(object, into: &reading)
        return try Self.finished(reading.result, property: property)
    }

    private static func read(_ object: IETF.RFC.`8259`.Object, into reading: inout Reading) throws(W3C.JSONLD.Error) {
        var nests: [String] = []
        for (key, value) in object {
            if key == "@context" { continue }
            guard let expanded = reading.active.expand(key, at: .vocabulary),
                W3C.JSONLD.isKeyword(expanded) || expanded.contains(":")
            else { continue }
            if W3C.JSONLD.isKeyword(expanded) {
                if expanded == "@nest" {
                    nests.append(key)
                } else {
                    try read(keyword: expanded, value, into: &reading)
                }
            } else {
                try read(property: expanded, key: key, value, into: &reading)
            }
        }
        for key in nests {
            guard let value = object[key] else { continue }
            let outer = reading.active
            reading.active = try reading.active.scoped(reading.active.terms[key], loader: reading.loader)
            for nested in W3C.JSONLD.elements(value) {
                guard let members = nested.object,
                    !members.keys.contains(where: { reading.active.expand($0, at: .vocabulary) == "@value" })
                else { throw .keyword("@nest") }
                try read(members, into: &reading)
            }
            reading.active = outer
        }
    }

    private static func read(keyword: String, _ value: IETF.RFC.`8259`.Value, into reading: inout Reading) throws(W3C.JSONLD.Error) {
        let active = reading.active
        let loader = reading.loader
        if reading.property == "@reverse" { throw .keyword("@reverse") }
        if reading.result[keyword] != nil, keyword != "@included", keyword != "@type" { throw .keyword(keyword) }
        var expanded: IETF.RFC.`8259`.Value
        switch keyword {
        case "@id":
            guard case .string(let string) = value else { throw .keyword(keyword) }
            expanded = active.expand(string, at: .document).map(IETF.RFC.`8259`.Value.string) ?? .null

        case "@type":
            var types: [IETF.RFC.`8259`.Value] = []
            for element in W3C.JSONLD.elements(value) {
                guard case .string(let string) = element else { throw .keyword(keyword) }
                let context = reading.types
                var iri: String?
                if let term = context.terms[string] {
                    iri = term.id
                } else {
                    iri = context.expand(string, at: .vocabulary)
                    if context.vocabulary == nil { iri = iri.map(context.resolve) }
                }
                if let iri { types.append(.string(iri)) }
            }
            if let existing = reading.result[keyword] {
                expanded = W3C.JSONLD.array(W3C.JSONLD.elements(existing) + types)
            } else {
                expanded = value.array == nil ? types.first ?? .null : W3C.JSONLD.array(types)
            }

        case "@graph":
            expanded = try active.expanding(value, property: "@graph", loader: loader)
            expanded = W3C.JSONLD.array(W3C.JSONLD.elements(expanded).filter { !$0.isNull })

        case "@included":
            let included = W3C.JSONLD.elements(try active.expanding(value, property: nil, loader: loader))
            guard !included.isEmpty, included.allSatisfy(W3C.JSONLD.isNode) else { throw .keyword(keyword) }
            expanded = W3C.JSONLD.array((reading.result[keyword].map(W3C.JSONLD.elements) ?? []) + included)

        case "@value":
            if !reading.isJSON {
                switch value {
                case .array, .object:
                    throw .keyword(keyword)

                default:
                    break
                }
            }
            reading.result[keyword] = value
            return

        case "@language", "@index":
            guard case .string = value else { throw .keyword(keyword) }
            expanded = value

        case "@direction":
            guard value == "ltr" || value == "rtl" else { throw .keyword(keyword) }
            expanded = value

        case "@list":
            guard let property = reading.property, property != "@graph" else { return }
            expanded = W3C.JSONLD.array(
                W3C.JSONLD.elements(try active.expanding(value, property: property, loader: loader)).filter { !$0.isNull }
            )

        case "@set":
            expanded = try active.expanding(value, property: reading.property, loader: loader)

        case "@reverse":
            guard value.object != nil else { throw .keyword(keyword) }
            let reversed = try active.expanding(value, property: "@reverse", loader: loader)
            guard let members = reversed.object else { return }
            if let doubled = members["@reverse"]?.object {
                for (property, items) in doubled {
                    W3C.JSONLD.add(items, to: &reading.result, at: property)
                }
            }
            for (property, items) in members where property != "@reverse" {
                try reverse(items, property: property, into: &reading.result)
            }
            return

        default:
            return
        }
        if expanded.isNull, keyword != "@id" { return }
        reading.result[keyword] = expanded
    }

    private static func reverse(
        _ items: IETF.RFC.`8259`.Value,
        property: String,
        into result: inout IETF.RFC.`8259`.Object
    ) throws(W3C.JSONLD.Error) {
        var map = result["@reverse"]?.object ?? IETF.RFC.`8259`.Object()
        for item in W3C.JSONLD.elements(items) {
            guard item["@value"] == nil, item["@list"] == nil else { throw .keyword("@reverse") }
            W3C.JSONLD.add(item, to: &map, at: property)
        }
        result["@reverse"] = .object(map)
    }

    private static func read(
        property: String,
        key: String,
        _ value: IETF.RFC.`8259`.Value,
        into reading: inout Reading
    ) throws(W3C.JSONLD.Error) {
        let active = reading.active
        let loader = reading.loader
        let term = active.terms[key]
        let containers = term?.containers ?? []
        var expanded: IETF.RFC.`8259`.Value =
            if term?.type == "@json" {
                W3C.JSONLD.object([(key: "@value", value: value), (key: "@type", value: "@json")])
            } else if containers.contains("@language"), let map = value.object {
                try active.expanding(languages: map, term: term)
            } else if let map = value.object,
                containers.contains("@index") || containers.contains("@type") || containers.contains("@id")
            {
                try active.expanding(map: map, key: key, loader: loader)
            } else {
                try active.expanding(value, property: key, loader: loader)
            }
        if expanded.isNull { return }
        if containers.contains("@list"), !W3C.JSONLD.isList(expanded) {
            expanded = W3C.JSONLD.object([(key: "@list", value: W3C.JSONLD.array(W3C.JSONLD.elements(expanded)))])
        }
        if containers.contains("@graph"), !containers.contains("@id"), !containers.contains("@index") {
            expanded = W3C.JSONLD.array(
                W3C.JSONLD.elements(expanded).map {
                    W3C.JSONLD.object([(key: "@graph", value: W3C.JSONLD.array(W3C.JSONLD.elements($0)))])
                }
            )
        }
        if term?.reverse != nil {
            try reverse(expanded, property: property, into: &reading.result)
        } else {
            W3C.JSONLD.add(expanded, to: &reading.result, at: property)
        }
    }

    private func expanding(languages map: IETF.RFC.`8259`.Object, term: W3C.JSONLD.Context.Term?) throws(W3C.JSONLD.Error) -> IETF.RFC.`8259`.Value {
        var result: [IETF.RFC.`8259`.Value] = []
        let written = term?.nulls.contains("@direction") == true ? nil : term?.direction ?? direction
        for (language, value) in map {
            for item in W3C.JSONLD.elements(value) {
                if item.isNull { continue }
                guard case .string = item else { throw .keyword("@language") }
                var members: [(key: String, value: IETF.RFC.`8259`.Value)] = [(key: "@value", value: item)]
                if expand(language, at: .vocabulary) != "@none", language != "@none" {
                    members.append((key: "@language", value: .string(language)))
                }
                if let written {
                    members.append((key: "@direction", value: .string(written.text)))
                }
                result.append(W3C.JSONLD.object(members))
            }
        }
        return W3C.JSONLD.array(result)
    }

    private func expanding(
        map: IETF.RFC.`8259`.Object,
        key: String,
        loader: W3C.JSONLD.Context.Loader
    ) throws(W3C.JSONLD.Error) -> IETF.RFC.`8259`.Value {
        let term = terms[key]
        let containers = term?.containers ?? []
        let indexKey = term?.index ?? "@index"
        var result: [IETF.RFC.`8259`.Value] = []
        for (index, value) in map {
            var context = self
            if containers.contains("@id") || containers.contains("@type") {
                context = previous.first ?? self
            }
            if containers.contains("@type"), let scoped = context.terms[index], scoped.context != nil {
                context = try context.scoped(scoped, loader: loader, overridesProtected: false)
            }
            let expandedIndex = expand(index, at: .vocabulary)
            let items = W3C.JSONLD.array(W3C.JSONLD.elements(value))
            let expanded = try context.expanding(items, property: key, loader: loader, fromMap: true)
            for var item in W3C.JSONLD.elements(expanded) {
                if containers.contains("@graph"), !W3C.JSONLD.isGraph(item) {
                    item = W3C.JSONLD.object([(key: "@graph", value: W3C.JSONLD.array(W3C.JSONLD.elements(item)))])
                }
                guard var members = item.object else { continue }
                if expandedIndex != "@none" {
                    if containers.contains("@index"), indexKey != "@index" {
                        let reExpanded = expanding(scalar: .string(index), property: indexKey)
                        guard let property = expand(indexKey, at: .vocabulary) else { throw .keyword("@index") }
                        let existing = members[property].map(W3C.JSONLD.elements) ?? []
                        members[property] = W3C.JSONLD.array([reExpanded] + existing)
                        if members["@value"] != nil { throw .keyword("@value") }
                    } else if containers.contains("@index") {
                        if members["@index"] == nil { members["@index"] = .string(index) }
                    } else if containers.contains("@id") {
                        if members["@id"] == nil, let iri = expand(index, at: .document) {
                            members["@id"] = .string(iri)
                        }
                    } else if containers.contains("@type"), let expandedIndex {
                        let existing = members["@type"].map(W3C.JSONLD.elements) ?? []
                        members["@type"] = W3C.JSONLD.array([.string(expandedIndex)] + existing)
                    }
                }
                result.append(.object(members))
            }
        }
        return W3C.JSONLD.array(result)
    }

    private static func finished(_ members: IETF.RFC.`8259`.Object, property: String?) throws(W3C.JSONLD.Error) -> IETF.RFC.`8259`.Value {
        var result = members
        if let value = result["@value"] {
            guard result.keys.allSatisfy({ ["@direction", "@index", "@language", "@type", "@value"].contains($0) })
            else { throw .keyword("@value") }
            if result["@type"] != nil, result["@language"] != nil || result["@direction"] != nil {
                throw .keyword("@type")
            }
            if result["@type"]?.string != "@json" {
                if value.isNull || value.array?.isEmpty == true { return .null }
                if value.string == nil, result["@language"] != nil { throw .keyword("@language") }
                if let type = result["@type"] {
                    guard let iri = type.string, W3C.JSONLD.isAbsolute(iri), !iri.contains(" ") else {
                        throw .keyword("@type")
                    }
                }
            }
        } else if let type = result["@type"] {
            result["@type"] = W3C.JSONLD.array(W3C.JSONLD.elements(type))
        } else if result["@set"] != nil || result["@list"] != nil {
            guard result.keys.allSatisfy({ ["@set", "@list", "@index"].contains($0) }) else {
                throw .keyword("@set")
            }
            if let set = result["@set"] { return set }
        }
        if result.keys == ["@language"] { return .null }
        if property == nil || property == "@graph" {
            if result.isEmpty || result["@value"] != nil || result["@list"] != nil { return .null }
            if result.keys == ["@id"] { return .null }
        }
        return .object(result)
    }
}
