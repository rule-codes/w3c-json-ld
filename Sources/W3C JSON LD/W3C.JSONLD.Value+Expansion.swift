import W3C

extension W3C.JSONLD.Value {

    func expanded(
        in active: W3C.JSONLD.Context.Active,
        term: W3C.JSONLD.Context.Term?,
        loader: W3C.JSONLD.Context.Loader
    ) throws(W3C.JSONLD.Error) -> Self {
        if term?.type == "@json", literal == nil {
            throw .unsupported("@json")
        }
        switch self {
        case .node(let node):
            return .node(try node.expanded(in: active, loader: loader))

        case .list(let values):
            var expanded: [Self] = []
            for value in values {
                expanded.append(try value.expanded(in: active, term: term, loader: loader))
            }
            return .list(expanded)

        case .literal(var literal):
            guard literal.isPlain else {
                if let type = literal.type {
                    literal.type = active.expand(type, at: .vocabulary) ?? type
                }
                return .literal(literal)
            }
            switch term?.type {
            case "@id":
                if let string = literal.string {
                    return .reference(active.expand(string, at: .document) ?? string)
                }

            case "@vocab":
                if let string = literal.string {
                    return .reference(active.expandRelative(string) ?? string)
                }

            case "@none", .none:
                break

            case .some(let type):
                literal.type = type
                return .literal(literal)
            }
            if literal.string != nil, let language = term?.language ?? active.language {
                literal.language = language
            }
            return .literal(literal)
        }
    }

    func compacted(to active: W3C.JSONLD.Context.Active, term: W3C.JSONLD.Context.Term?) -> Self {
        switch self {
        case .node(let node):
            if let id = node.id, node.types.isEmpty, node.properties.isEmpty {
                if term?.type == "@id" { return .string(active.compact(id, at: .document)) }
                if term?.type == "@vocab" { return .string(active.compact(id, at: .vocabulary)) }
            }
            return .node(node.compacted(to: active))

        case .list(let values):
            return .list(values.map { $0.compacted(to: active, term: term) })

        case .literal(var literal):
            if let type = literal.type {
                if type == term?.type {
                    literal.type = nil
                } else {
                    literal.type = active.compact(type, at: .vocabulary)
                }
            }
            if let language = literal.language, language == term?.language ?? active.language, term?.type == nil {
                literal.language = nil
            }
            return .literal(literal)
        }
    }
}
