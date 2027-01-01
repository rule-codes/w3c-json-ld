public import W3C

extension W3C.JSONLD.Literal {

    public enum Scalar: Sendable, Hashable {

        case string(String)

        case number(IETF.RFC.`8259`.Number)

        case bool(Bool)

        case json(IETF.RFC.`8259`.Value)
    }
}
