public import W3C

extension W3C.JSONLD {

    public struct Document: Sendable, Hashable {

        public var context: Context? {
            didSet { source = nil }
        }

        public var body: Body {
            didSet { source = nil }
        }

        var source: IETF.RFC.`8259`.Value?

        public init(context: Context? = nil, body: Body) {
            self.context = context
            self.body = body
        }
    }
}

extension W3C.JSONLD.Document {

    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.context == rhs.context && lhs.body == rhs.body
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(context)
        hasher.combine(body)
    }

    public init(_ node: W3C.JSONLD.Node, context: W3C.JSONLD.Context? = nil) {
        self.init(context: context, body: .node(node))
    }

    public init(graph nodes: [W3C.JSONLD.Node], context: W3C.JSONLD.Context? = nil) {
        self.init(context: context, body: .graph(nodes))
    }

    public init<Value: W3C.JSONLD.Representable>(_ value: Value) {
        self.init(value.node, context: Value.context)
    }

    public init<each Value: W3C.JSONLD.Representable>(graph values: repeat each Value) {
        var contexts: [W3C.JSONLD.Context] = []
        repeat contexts.append((each Value).context)
        let shared = contexts.first.flatMap { first in contexts.allSatisfy { $0 == first } ? first : nil }
        var nodes: [W3C.JSONLD.Node] = []
        repeat nodes.append(shared == nil ? (each values).node.under((each Value).context) : (each values).node)
        self.init(graph: nodes, context: shared)
    }
}

extension W3C.JSONLD.Document {

    public var nodes: [W3C.JSONLD.Node] {
        switch body {
        case .node(let node): [node]
        case .graph(let nodes): nodes
        }
    }

    public func expanded(
        base: String? = nil,
        loader: W3C.JSONLD.Context.Loader = .none
    ) throws(W3C.JSONLD.Error) -> Self {
        let document = try Self(W3C.JSONLD.expanded(source ?? value, base: base, loader: loader))
        if case .node = body, document.nodes.count == 1, let node = document.nodes.first {
            return Self(node)
        }
        return document
    }

    public func compacted(
        to context: W3C.JSONLD.Context,
        base: String? = nil,
        loader: W3C.JSONLD.Context.Loader = .none
    ) throws(W3C.JSONLD.Error) -> IETF.RFC.`8259`.Value {
        try W3C.JSONLD.compacted(source ?? value, to: context.value, base: base, loader: loader)
    }
}
