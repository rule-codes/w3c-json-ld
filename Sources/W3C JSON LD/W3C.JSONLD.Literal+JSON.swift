public import W3C

extension W3C.JSONLD.Literal {

    public var value: IETF.RFC.`8259`.Value {
        let scalar: IETF.RFC.`8259`.Value =
            switch self.scalar {
            case .string(let string): .string(string)
            case .number(let number): .number(number)
            case .bool(let bool): .bool(bool)
            case .json(let json): json
            }
        guard !isPlain else { return scalar }
        var members: [(key: String, value: IETF.RFC.`8259`.Value)] = [(key: "@value", value: scalar)]
        if let type {
            members.append((key: "@type", value: .string(type)))
        }
        if let language {
            members.append((key: "@language", value: .string(language.value)))
        }
        if let direction {
            members.append((key: "@direction", value: .string(direction.text)))
        }
        if let index {
            members.append((key: "@index", value: .string(index)))
        }
        return .object(IETF.RFC.`8259`.Object(members))
    }

    init?(_ object: IETF.RFC.`8259`.Object) throws(W3C.JSONLD.Error) {
        let scalar: Scalar
        let isJSON = object["@type"]?.string == "@json"
        switch object["@value"] {
        case .none:
            return nil

        case .some(let json) where isJSON:
            scalar = .json(json)

        case .null:
            return nil

        case .string(let string):
            scalar = .string(string)

        case .number(let number):
            scalar = .number(number)

        case .bool(let bool):
            scalar = .bool(bool)

        case .array, .object:
            throw .keyword("@value")
        }
        self.init(scalar)
        for (key, value) in object {
            switch (key, value) {
            case ("@value", _):
                continue

            case ("@type", .string(let type)):
                self.type = type

            case ("@language", .string(let language)):
                self.language = try W3C.JSONLD.Context.tag(language)

            case ("@direction", .string(let direction)):
                guard let direction = Direction(direction) else { throw .keyword("@direction") }
                self.direction = direction

            case ("@index", .string(let index)):
                self.index = index

            default:
                throw .keyword(key)
            }
        }
        if let type, language != nil || direction != nil || type.hasPrefix("_:") || type.contains(" ") {
            throw .keyword("@type")
        }
        if language != nil, string == nil {
            throw .keyword("@value")
        }
    }
}
