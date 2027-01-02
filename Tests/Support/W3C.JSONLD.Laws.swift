public import W3C_JSON_LD

extension W3C.JSONLD {

    public enum Laws {}
}

extension W3C.JSONLD.Laws {

    public static func terms<Value: W3C.JSONLD.Representable>(
        _ value: Value,
        loader: W3C.JSONLD.Context.Loader = .none
    ) throws(W3C.JSONLD.Error) -> Bool {
        let node = value.node
        let expanded = try W3C.JSONLD.Document(value).expanded(loader: loader)
        guard expanded.nodes.count == 1, let written = expanded.nodes.first else {
            return expanded.nodes.isEmpty && node.types.isEmpty && node.properties.isEmpty
        }
        return written.types.count == node.types.count
            && written.properties.count == node.properties.count
            && (written.id == nil) == (node.id == nil)
    }
}
