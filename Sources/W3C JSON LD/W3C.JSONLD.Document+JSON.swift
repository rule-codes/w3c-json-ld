public import W3C

extension W3C.JSONLD.Document {

    public var bytes: [UInt8] {
        IETF.RFC.`8259`.Encode.encode(value)
    }

    public var value: IETF.RFC.`8259`.Value {
        switch body {
        case .node(let node):
            return if let context { node.under(context).value } else { node.value }

        case .graph(let nodes):
            var members: [(key: String, value: IETF.RFC.`8259`.Value)] = []
            if let context {
                members.append((key: "@context", value: context.value))
            }
            members.append((key: "@graph", value: .array(IETF.RFC.`8259`.Array(nodes.map(\.value)))))
            return .object(IETF.RFC.`8259`.Object(members))
        }
    }
}

extension W3C.JSONLD.Document {

    public init<Bytes: Swift.Collection<UInt8>>(parsing bytes: Bytes) throws(W3C.JSONLD.Error) {
        let contiguous = bytes.withContiguousStorageIfAvailable { units in
            let units = unsafe units.span
            return units.bytes { Self.read($0) }
        }
        if let contiguous {
            try self.init(contiguous)
        } else {
            let copied = bytes.map { Byte(bitPattern: $0) }
            try self.init(Self.read(copied.span))
        }
    }

    init(_ result: Result<IETF.RFC.`8259`.Value, IETF.RFC.`8259`.Error>) throws(W3C.JSONLD.Error) {
        switch result {
        case .success(let value):
            try self.init(value)

        case .failure(let error):
            throw .json(error)
        }
    }

    static func read(_ bytes: borrowing Swift.Span<Byte>) -> Result<IETF.RFC.`8259`.Value, IETF.RFC.`8259`.Error> {
        do throws(IETF.RFC.`8259`.Error) {
            return .success(try IETF.RFC.`8259`.Decode.parse(bytes))
        } catch {
            return .failure(error)
        }
    }

    public init(_ value: IETF.RFC.`8259`.Value) throws(W3C.JSONLD.Error) {
        switch value {
        case .object(let object):
            let keys = Set(object.keys)
            if let graph = object["@graph"] {
                guard keys.isSubset(of: ["@context", "@graph"]) else {
                    throw .unsupported("@graph")
                }
                let context = try object["@context"].map(W3C.JSONLD.Context.init)
                let nodes = try W3C.JSONLD.Node.nodes(graph)
                self.init(graph: nodes, context: context)
            } else {
                var node = try W3C.JSONLD.Node(object)
                let context = node.context
                node.context = nil
                self.init(node, context: context)
            }

        case .array(let array):
            var nodes: [W3C.JSONLD.Node] = []
            for element in array {
                nodes += try W3C.JSONLD.Node.nodes(element)
            }
            self.init(graph: nodes)

        default:
            throw .document
        }
    }
}
