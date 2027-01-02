public import W3C

extension W3C.JSONLD.Context {

    public struct Active: Sendable, Hashable {

        public var base: String?

        public var vocabulary: String?

        public var language: IETF.RFC.`5646`.Tag?

        public var direction: W3C.JSONLD.Literal.Direction?

        public var terms: [String: Term]

        var location: String?

        var references: W3C.JSONLD.References

        var previous: [Self]

        public init(base: String? = nil) {
            self.base = base
            self.vocabulary = nil
            self.language = nil
            self.direction = nil
            self.terms = [:]
            self.location = base
            self.references = .relativized
            self.previous = []
        }
    }
}

extension W3C.JSONLD.Context.Active {

    public func applying(
        _ context: W3C.JSONLD.Context,
        loader: W3C.JSONLD.Context.Loader = .none
    ) throws(W3C.JSONLD.Error) -> Self {
        try applying(context, Processing(loader: loader, location: location))
    }

    public func expand(_ value: String, at position: W3C.JSONLD.Context.Position) -> String? {
        if W3C.JSONLD.isKeyword(value) { return value }
        if W3C.JSONLD.looksLikeKeyword(value) { return nil }
        let isVocabulary = position == .vocabulary
        if let term = terms[value], let id = term.id, W3C.JSONLD.isKeyword(id) { return id }
        if isVocabulary, let term = terms[value] { return term.id }
        if let colon = value.dropFirst().firstIndex(of: ":") {
            let prefix = String(value[..<colon])
            let suffix = value[value.index(after: colon)...]
            if prefix == "_" || suffix.hasPrefix("//") { return value }
            if let term = terms[prefix], term.isPrefix, let iri = term.id {
                return iri + suffix
            }
            if W3C.JSONLD.isAbsolute(value) { return value }
        }
        if isVocabulary, let vocabulary {
            return vocabulary + value
        }
        if !isVocabulary {
            return resolve(value)
        }
        return value
    }

    func resolve(_ value: String) -> String {
        W3C.JSONLD.resolve(value, against: base)
    }
}
