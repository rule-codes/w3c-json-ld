import Product_Macro
public import W3C

extension W3C.JSONLD.Context {

    @Memberwise
    public struct Definition: Sendable, Hashable {

        public var base: String?

        public var vocabulary: String?

        public var language: IETF.RFC.`5646`.Tag?

        public var direction: W3C.JSONLD.Literal.Direction?

        public var imported: String?

        public var propagates: Bool?

        public var protected: Bool?

        public var version: Bool = false

        public var nulls: Set<String> = []

        public var terms: [Term] = []
    }
}
