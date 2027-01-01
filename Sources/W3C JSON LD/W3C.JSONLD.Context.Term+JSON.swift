public import W3C

extension W3C.JSONLD.Context.Term {

    public var value: IETF.RFC.`8259`.Value {
        if isSimple, let id {
            return .string(id)
        }
        var members: [(key: String, value: IETF.RFC.`8259`.Value)] = []
        if let id {
            members.append((key: "@id", value: .string(id)))
        }
        if let reverse {
            members.append((key: "@reverse", value: .string(reverse)))
        }
        if let type {
            members.append((key: "@type", value: .string(type)))
        }
        if containers.count == 1, let container = containers.first {
            members.append((key: "@container", value: .string(container)))
        } else if !containers.isEmpty {
            members.append((key: "@container", value: W3C.JSONLD.array(containers.sorted().map { .string($0) })))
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
        if let nest {
            members.append((key: "@nest", value: .string(nest)))
        }
        if let context {
            members.append((key: "@context", value: context.value))
        }
        if let prefix {
            members.append((key: "@prefix", value: .bool(prefix)))
        }
        if let protected {
            members.append((key: "@protected", value: .bool(protected)))
        }
        for name in nulls.sorted() {
            members.append((key: name, value: .null))
        }
        guard !members.isEmpty || isExpanded else { return .null }
        return .object(IETF.RFC.`8259`.Object(members))
    }

    init(_ name: String, _ value: IETF.RFC.`8259`.Value) throws(W3C.JSONLD.Error) {
        switch value {
        case .null:
            self.init(name, id: nil)

        case .string(let id):
            self.init(name, id: id)

        case .object(let object):
            self.init(name, id: nil, isExpanded: true)
            for (key, value) in object {
                try read(key, value)
            }

        default:
            throw .keyword(name)
        }
    }

    private mutating func read(_ key: String, _ value: IETF.RFC.`8259`.Value) throws(W3C.JSONLD.Error) {
        switch (key, value) {
        case ("@id", .string(let id)):
            self.id = id

        case ("@reverse", .string(let reverse)):
            self.reverse = reverse

        case ("@type", .string(let type)):
            self.type = type

        case ("@container", .null):
            nulls.insert(key)

        case ("@container", .string(let container)):
            containers = [container]

        case ("@container", .array(let array)):
            for element in array {
                guard case .string(let container) = element else { throw .keyword(key) }
                containers.insert(container)
            }

        case ("@language", .string(let language)):
            self.language = try W3C.JSONLD.Context.tag(language)

        case ("@direction", .string(let text)):
            guard let direction = W3C.JSONLD.Literal.Direction(text) else { throw .keyword(key) }
            self.direction = direction

        case ("@id", .null), ("@language", .null), ("@direction", .null):
            nulls.insert(key)

        case ("@index", .string(let index)):
            self.index = index

        case ("@nest", .string(let nest)):
            self.nest = nest

        case ("@context", _):
            context = try W3C.JSONLD.Context(value)

        case ("@prefix", .bool(let prefix)):
            self.prefix = prefix

        case ("@protected", .bool(let protected)):
            self.protected = protected

        default:
            throw .keyword(key)
        }
    }
}
