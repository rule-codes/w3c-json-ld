public import W3C

extension W3C.JSONLD.Context.Definition {

    public var value: IETF.RFC.`8259`.Value {
        var members: [(key: String, value: IETF.RFC.`8259`.Value)] = []
        if version {
            members.append((key: "@version", value: 1.1))
        }
        if let imported {
            members.append((key: "@import", value: .string(imported)))
        }
        if let base {
            members.append((key: "@base", value: .string(base)))
        }
        if let vocabulary {
            members.append((key: "@vocab", value: .string(vocabulary)))
        }
        if let language {
            members.append((key: "@language", value: .string(language.value)))
        }
        if let direction {
            members.append((key: "@direction", value: .string(direction.text)))
        }
        for name in nulls.sorted() {
            members.append((key: name, value: .null))
        }
        if let propagates {
            members.append((key: "@propagate", value: .bool(propagates)))
        }
        if let protected {
            members.append((key: "@protected", value: .bool(protected)))
        }
        for term in terms {
            members.append((key: term.name, value: term.value))
        }
        return .object(IETF.RFC.`8259`.Object(members))
    }

    init(_ object: IETF.RFC.`8259`.Object) throws(W3C.JSONLD.Error) {
        self.init()
        for (key, value) in object {
            switch (key, value) {
            case ("@base", .string(let base)):
                self.base = base

            case ("@vocab", .string(let vocabulary)):
                self.vocabulary = vocabulary

            case ("@language", .string(let language)):
                self.language = try W3C.JSONLD.Context.tag(language)

            case ("@direction", .string(let text)):
                guard let direction = W3C.JSONLD.Literal.Direction(text) else { throw .keyword(key) }
                self.direction = direction

            case ("@base", .null), ("@vocab", .null), ("@language", .null), ("@direction", .null):
                nulls.insert(key)

            case ("@import", .string(let imported)):
                self.imported = imported

            case ("@propagate", .bool(let propagates)):
                self.propagates = propagates

            case ("@protected", .bool(let protected)):
                self.protected = protected

            case ("@version", .number(let number)) where number.double == 1.1:
                version = true

            case ("@type", .object(let type))
            where !type.isEmpty
                && type.allSatisfy({ $0.key == "@protected" || ($0.key == "@container" && $0.value == "@set") }):
                terms.append(try W3C.JSONLD.Context.Term(key, value))

            case _ where W3C.JSONLD.isKeyword(key):
                throw .keyword(key)

            default:
                guard !key.isEmpty else { throw .keyword(key) }
                terms.append(try W3C.JSONLD.Context.Term(key, value))
            }
        }
    }
}
