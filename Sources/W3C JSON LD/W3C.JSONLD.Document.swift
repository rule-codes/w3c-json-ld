public import W3C

extension W3C.JSONLD {

    public struct Document: Sendable, Hashable {

        public var context: Context?

        public var body: Body

        public init(context: Context? = nil, body: Body) {
            self.context = context
            self.body = body
        }
    }
}

extension W3C.JSONLD.Document {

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
        var active = W3C.JSONLD.Context.Active(base: base)
        if let context {
            active = try active.applying(context, loader: loader)
        }
        var expanded: [W3C.JSONLD.Node] = []
        for node in nodes {
            let node = try node.expanded(in: active, loader: loader)
            if !node.types.isEmpty || !node.properties.isEmpty {
                expanded.append(node)
            }
        }
        if case .node = body, let node = expanded.first {
            return Self(node)
        }
        return Self(graph: expanded)
    }

    public func compacted(
        to context: W3C.JSONLD.Context,
        base: String? = nil,
        loader: W3C.JSONLD.Context.Loader = .none
    ) throws(W3C.JSONLD.Error) -> Self {
        let expanded = try expanded(base: base, loader: loader)
        let active = try W3C.JSONLD.Context.Active(base: base).applying(context, loader: loader)
        let nodes = expanded.nodes.map { $0.compacted(to: active) }
        let written: W3C.JSONLD.Context? = context == .definition(.init()) ? nil : context
        guard nodes.count > 1 else {
            return Self(nodes.first ?? W3C.JSONLD.Node(), context: written)
        }
        return Self(graph: nodes, context: written)
    }
}
