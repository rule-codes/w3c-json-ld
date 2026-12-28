public import W3C

extension W3C.JSONLD.Node {

    public func expanded(
        in active: W3C.JSONLD.Context.Active = W3C.JSONLD.Context.Active(),
        loader: W3C.JSONLD.Context.Loader = .none
    ) throws(W3C.JSONLD.Error) -> Self {
        var active = active
        if let context {
            active = try active.applying(context, loader: loader)
        }
        var result = Self()
        if let id {
            result.id = active.expand(id, at: .document) ?? id
        }
        result.types = types.compactMap { active.expandRelative($0) }
        var keys: Set<String> = []
        for property in properties {
            guard let key = active.expand(property.key, at: .vocabulary) else { continue }
            let term = active.terms[property.key]
            switch key {
            case "@id":
                if result.id == nil, let value = property.values.first?.literal?.string {
                    result.id = active.expand(value, at: .document) ?? value
                }

            case "@type":
                for value in property.values {
                    if let value = value.literal?.string, let type = active.expandRelative(value) {
                        result.types.append(type)
                    }
                }

            default:
                guard !W3C.JSONLD.isKeyword(key) else { throw .unsupported(key) }
                guard key.contains(":") else { continue }
                var values: [W3C.JSONLD.Value] = []
                for value in property.values {
                    values.append(try value.expanded(in: active, term: term, loader: loader))
                }
                if term?.container == "@list", !(values.count == 1 && values.first?.list != nil) {
                    values = [.list(values)]
                }
                if !values.isEmpty {
                    result[key] += values
                    keys.insert(key)
                } else if property.values.isEmpty, keys.insert(key).inserted {
                    result.properties.append(W3C.JSONLD.Node.Property(key, []))
                }
            }
        }
        return result
    }

    public func compacted(to active: W3C.JSONLD.Context.Active) -> Self {
        var result = Self()
        result.id = id.map { active.compact($0, at: .document) }
        result.types = types.map { active.compact($0, at: .vocabulary) }
        for property in properties {
            let key = active.compact(property.key, at: .vocabulary)
            let term = active.terms[key]
            result[key] += property.values.map { $0.compacted(to: active, term: term) }
        }
        return result
    }
}
