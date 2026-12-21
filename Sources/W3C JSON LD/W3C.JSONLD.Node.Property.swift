public import W3C

extension W3C.JSONLD.Node {

    public struct Property: Sendable, Hashable {

        public var key: String

        public var values: [W3C.JSONLD.Value]

        public init(_ key: String, _ values: [W3C.JSONLD.Value]) {
            self.key = key
            self.values = values
        }
    }
}
