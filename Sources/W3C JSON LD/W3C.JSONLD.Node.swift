public import W3C

extension W3C.JSONLD {

    public struct Node: Sendable, Hashable {

        public var context: Context?

        public var id: String?

        public var types: [String]

        public var properties: [Property]

        public init(
            id: String? = nil,
            types: [String] = [],
            properties: [Property] = [],
            context: Context? = nil
        ) {
            self.context = context
            self.id = id
            self.types = types
            self.properties = properties
        }
    }
}

extension W3C.JSONLD.Node {

    public subscript(key: String) -> [W3C.JSONLD.Value] {
        get {
            properties.first { $0.key == key }?.values ?? []
        }
        set {
            if let index = properties.firstIndex(where: { $0.key == key }) {
                if newValue.isEmpty {
                    properties.removeAll { $0.key == key }
                } else {
                    properties[index].values = newValue
                }
            } else if !newValue.isEmpty {
                properties.append(Property(key, newValue))
            }
        }
    }
}

extension W3C.JSONLD.Node {

    func under(_ outer: W3C.JSONLD.Context) -> Self {
        var node = self
        node.context = if let context { .list([outer, context]) } else { outer }
        return node
    }
}
