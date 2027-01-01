public import W3C

extension W3C.JSONLD.Context.Active {

    struct Inverse {

        struct Choices {

            var language: [String: String] = [:]

            var type: [String: String] = [:]

            var any: [String: String] = [:]
        }

        var entries: [String: [String: Choices]] = [:]
    }

    var inverse: Inverse {
        var result = Inverse()
        let fallback = language.map { $0.value.lowercased() } ?? "@none"
        for name in terms.keys.sorted(by: Self.shorter) {
            guard let term = terms[name], let id = term.id else { continue }
            let container = term.containers.isEmpty ? "@none" : term.containers.sorted().joined()
            var choices = result.entries[id]?[container] ?? Inverse.Choices(any: ["@none": name])
            let tag = term.language.map { $0.value.lowercased() }
            let hasLanguage = tag != nil || term.nulls.contains("@language")
            let hasDirection = term.direction != nil || term.nulls.contains("@direction")
            if term.reverse != nil {
                Self.insert(name, &choices.type, "@reverse")
            } else if term.type == "@none" {
                Self.insert(name, &choices.language, "@any")
                Self.insert(name, &choices.type, "@any")
            } else if let type = term.type {
                Self.insert(name, &choices.type, type)
            } else if hasLanguage, hasDirection {
                let key: String =
                    switch (tag, term.direction) {
                    case (let tag?, let direction?): "\(tag)_\(direction.text)"

                    case (let tag?, nil): tag

                    case (nil, let direction?): "_\(direction.text)"

                    case (nil, nil): "@null"
                    }
                Self.insert(name, &choices.language, key)
            } else if hasLanguage {
                Self.insert(name, &choices.language, tag ?? "@null")
            } else if hasDirection {
                Self.insert(name, &choices.language, term.direction.map { "_\($0.text)" } ?? "@none")
            } else {
                if let direction {
                    Self.insert(name, &choices.language, "\(language?.value.lowercased() ?? "")_\(direction.text)")
                } else {
                    Self.insert(name, &choices.language, fallback)
                }
                Self.insert(name, &choices.language, "@none")
                Self.insert(name, &choices.type, "@none")
            }
            result.entries[id, default: [:]][container] = choices
        }
        return result
    }

    private static func insert(_ name: String, _ map: inout [String: String], _ key: String) {
        if map[key] == nil { map[key] = name }
    }

    public func compact(_ iri: String, at position: W3C.JSONLD.Context.Position) -> String {
        compact(iri, value: nil, isVocabulary: position == .vocabulary, isReverse: false, inverse)
    }

    static func shorter(_ lhs: String, _ rhs: String) -> Bool {
        lhs.utf8.count != rhs.utf8.count
            ? lhs.utf8.count < rhs.utf8.count : lhs.utf8.lexicographicallyPrecedes(rhs.utf8)
    }

    func compact(
        _ iri: String,
        value: IETF.RFC.`8259`.Value?,
        isVocabulary: Bool,
        isReverse: Bool,
        _ inverse: Inverse
    ) -> String {
        if isVocabulary, inverse.entries[iri] != nil,
            let term = selected(iri, value: value, isReverse: isReverse, inverse)
        {
            return term
        }
        if isVocabulary, let vocabulary, iri.hasPrefix(vocabulary), iri.utf8.count > vocabulary.utf8.count {
            let suffix = String(iri.dropFirst(vocabulary.count))
            if terms[suffix] == nil { return suffix }
        }
        var candidate: String?
        for (name, term) in terms where term.isPrefix {
            guard let id = term.id, id != iri, iri.hasPrefix(id) else { continue }
            let compacted = name + ":" + iri.dropFirst(id.count)
            if let existing = terms[compacted], existing.id != iri || value != nil { continue }
            if let best = candidate, !Self.shorter(compacted, best) { continue }
            candidate = compacted
        }
        if let candidate { return candidate }
        if !isVocabulary, let base { return W3C.JSONLD.relative(iri, to: base) }
        return iri
    }

    private func selected(
        _ iri: String,
        value: IETF.RFC.`8259`.Value?,
        isReverse: Bool,
        _ inverse: Inverse
    ) -> String? {
        let object = value?.object
        let fallback = language.map { $0.value.lowercased() } ?? "@none"
        let defaultLanguage = direction.map { "\(language?.value.lowercased() ?? "")_\($0.text)" } ?? fallback
        var containers: [String] = []
        var kind = "@language"
        var wanted = "@null"
        let isGraph = value.map(W3C.JSONLD.isGraph) ?? false
        if object?["@index"] != nil, !isGraph {
            containers += ["@index", "@index@set"]
        }
        if isReverse {
            kind = "@type"
            wanted = "@reverse"
            containers.append("@set")
        } else if let list = object?["@list"] {
            if object?["@index"] == nil { containers.append("@list") }
            var commonType: String?
            var commonLanguage: String?
            let items = W3C.JSONLD.elements(list)
            if items.isEmpty { commonLanguage = defaultLanguage }
            for item in items {
                var itemLanguage = "@none"
                var itemType = "@none"
                if item["@value"] != nil {
                    if let text = item["@direction"]?.string {
                        itemLanguage = "\(item["@language"]?.string?.lowercased() ?? "")_\(text)"
                    } else if let tag = item["@language"]?.string {
                        itemLanguage = tag.lowercased()
                    } else if let type = item["@type"]?.string {
                        itemType = type
                    } else {
                        itemLanguage = "@null"
                    }
                } else {
                    itemType = "@id"
                }
                if commonLanguage == nil {
                    commonLanguage = itemLanguage
                } else if commonLanguage != itemLanguage, item["@value"] != nil {
                    commonLanguage = "@none"
                }
                if commonType == nil {
                    commonType = itemType
                } else if commonType != itemType {
                    commonType = "@none"
                }
            }
            if let commonType, commonType != "@none" {
                kind = "@type"
                wanted = commonType
            } else {
                wanted = commonLanguage ?? "@none"
            }
        } else if isGraph {
            if object?["@index"] != nil { containers += ["@graph@index", "@graph@index@set"] }
            if object?["@id"] != nil { containers += ["@graph@id", "@graph@id@set"] }
            containers += ["@graph", "@graph@set", "@set"]
            if object?["@index"] == nil { containers += ["@graph@index", "@graph@index@set"] }
            if object?["@id"] == nil { containers += ["@graph@id", "@graph@id@set"] }
            containers += ["@index", "@index@set"]
            kind = "@type"
            wanted = "@id"
        } else {
            if object?["@value"] != nil {
                if let text = object?["@direction"]?.string, object?["@index"] == nil {
                    wanted = "\(object?["@language"]?.string?.lowercased() ?? "")_\(text)"
                    containers += ["@language", "@language@set"]
                } else if let tag = object?["@language"]?.string, object?["@index"] == nil {
                    wanted = tag.lowercased()
                    containers += ["@language", "@language@set"]
                } else if let type = object?["@type"]?.string {
                    wanted = type
                    kind = "@type"
                }
            } else {
                kind = "@type"
                wanted = "@id"
                containers += ["@id", "@id@set", "@type", "@set@type"]
            }
            containers.append("@set")
        }
        containers.append("@none")
        if object?["@index"] == nil { containers += ["@index", "@index@set"] }
        if object?.keys == ["@value"] { containers += ["@language", "@language@set"] }
        var preferred: [String] = []
        if wanted == "@reverse" { preferred.append("@reverse") }
        if wanted == "@id" || wanted == "@reverse", let id = object?["@id"]?.string {
            let compacted = compact(id, value: nil, isVocabulary: true, isReverse: false, inverse)
            preferred += terms[compacted]?.id == id ? ["@vocab", "@id", "@none"] : ["@id", "@vocab", "@none"]
        } else {
            preferred += [wanted, "@none"]
            if let list = object?["@list"], W3C.JSONLD.elements(list).isEmpty {
                kind = "@any"
            }
        }
        preferred.append("@any")
        for entry in preferred {
            if let underscore = entry.firstIndex(of: "_") {
                preferred.append(String(entry[underscore...]))
                break
            }
        }
        guard let map = inverse.entries[iri] else { return nil }
        for container in containers {
            guard let choices = map[container] else { continue }
            let values: [String: String] =
                switch kind {
                case "@language": choices.language
                case "@type": choices.type
                default: choices.any
                }
            for entry in preferred {
                if let term = values[entry] { return term }
            }
        }
        return nil
    }
}
