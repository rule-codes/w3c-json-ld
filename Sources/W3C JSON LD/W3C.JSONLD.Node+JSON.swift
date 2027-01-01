public import W3C

extension W3C.JSONLD.Node {

    static func nodes(_ value: IETF.RFC.`8259`.Value) throws(W3C.JSONLD.Error) -> [Self] {
        switch value {
        case .null:
            return []

        case .object(let object):
            return [try Self(object)]

        case .array(let array):
            var nodes: [Self] = []
            for element in array {
                nodes += try Self.nodes(element)
            }
            return nodes

        default:
            throw .keyword("@graph")
        }
    }

    public var value: IETF.RFC.`8259`.Value {
        var members: [(key: String, value: IETF.RFC.`8259`.Value)] = []
        if let context {
            members.append((key: "@context", value: context.value))
        }
        if let id {
            members.append((key: "@id", value: .string(id)))
        }
        if types.count == 1, let type = types.first {
            members.append((key: "@type", value: .string(type)))
        } else if !types.isEmpty {
            members.append((key: "@type", value: .array(IETF.RFC.`8259`.Array(types.map { .string($0) }))))
        }
        for property in properties where !property.values.isEmpty {
            if property.values.count == 1, let value = property.values.first {
                members.append((key: property.key, value: value.value))
            } else {
                members.append((key: property.key, value: .array(IETF.RFC.`8259`.Array(property.values.map(\.value)))))
            }
        }
        return .object(IETF.RFC.`8259`.Object(members))
    }

    public init(_ object: IETF.RFC.`8259`.Object) throws(W3C.JSONLD.Error) {
        self.init()
        var keys: Set<String> = []
        for (key, value) in object {
            switch key {
            case "@context":
                context = try W3C.JSONLD.Context(value)

            case "@id" where value.isNull:
                continue

            case "@id":
                guard case .string(let id) = value else { throw .keyword("@id") }
                self.id = id

            case "@type":
                switch value {
                case .string(let type):
                    types.append(type)

                case .array(let array):
                    for element in array {
                        guard case .string(let type) = element else { throw .keyword("@type") }
                        types.append(type)
                    }

                default:
                    throw .keyword("@type")
                }

            case _ where W3C.JSONLD.looksLikeKeyword(key) && !W3C.JSONLD.isKeyword(key):
                continue

            default:
                let values = try W3C.JSONLD.Value.values(value)
                if !values.isEmpty {
                    self[key] += values
                    keys.insert(key)
                } else if value.array != nil || value["@set"] != nil, keys.insert(key).inserted {
                    properties.append(W3C.JSONLD.Node.Property(key, []))
                }
            }
        }
    }
}
