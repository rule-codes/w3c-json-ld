public import W3C

extension W3C.JSONLD {

    public enum Value: Sendable, Hashable {

        case literal(Literal)

        case node(Node)

        case list([Value])
    }
}

extension W3C.JSONLD.Value {

    public static func string(_ value: String) -> Self {
        .literal(W3C.JSONLD.Literal(.string(value)))
    }

    public static func number(_ value: IETF.RFC.`8259`.Number) -> Self {
        .literal(W3C.JSONLD.Literal(.number(value)))
    }

    public static func reference(_ id: String) -> Self {
        .node(W3C.JSONLD.Node(id: id))
    }
}

extension W3C.JSONLD.Value {

    public var literal: W3C.JSONLD.Literal? {
        guard case .literal(let value) = self else { return nil }
        return value
    }

    public var node: W3C.JSONLD.Node? {
        guard case .node(let value) = self else { return nil }
        return value
    }

    public var list: [W3C.JSONLD.Value]? {
        guard case .list(let value) = self else { return nil }
        return value
    }
}
