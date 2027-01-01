public import W3C

extension W3C.JSONLD.Context {

    public struct Definition: Sendable, Hashable {

        public var base: String?

        public var vocabulary: String?

        public var language: IETF.RFC.`5646`.Tag?

        public var direction: W3C.JSONLD.Literal.Direction?

        public var imported: String?

        public var propagates: Bool?

        public var protected: Bool?

        public var version: Bool

        public var nulls: Set<String>

        public var terms: [Term]

        public init(
            base: String? = nil,
            vocabulary: String? = nil,
            language: IETF.RFC.`5646`.Tag? = nil,
            direction: W3C.JSONLD.Literal.Direction? = nil,
            imported: String? = nil,
            propagates: Bool? = nil,
            protected: Bool? = nil,
            version: Bool = false,
            nulls: Set<String> = [],
            terms: [Term] = []
        ) {
            self.base = base
            self.vocabulary = vocabulary
            self.language = language
            self.direction = direction
            self.imported = imported
            self.propagates = propagates
            self.protected = protected
            self.version = version
            self.nulls = nulls
            self.terms = terms
        }
    }
}
