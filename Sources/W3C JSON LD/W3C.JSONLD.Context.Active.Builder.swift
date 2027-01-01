import W3C

extension W3C.JSONLD.Context.Active {

    struct Builder {

        var processing: Processing

        var protected: Bool

        var local: [String: W3C.JSONLD.Context.Term] = [:]

        var defined: [String: Bool] = [:]
    }
}
