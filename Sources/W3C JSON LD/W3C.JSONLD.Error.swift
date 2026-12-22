public import W3C

extension W3C.JSONLD {

    public enum Error: Swift.Error, Equatable {

        case json(IETF.RFC.`8259`.Error)

        case document

        case keyword(String)

        case unsupported(String)

        case context(String)

        case recursion(String)
    }
}

extension W3C.JSONLD.Error: Swift.Hashable {}
