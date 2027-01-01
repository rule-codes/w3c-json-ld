public import W3C

extension W3C.JSONLD.Node {

    public func expanded(
        in active: W3C.JSONLD.Context.Active = W3C.JSONLD.Context.Active(),
        loader: W3C.JSONLD.Context.Loader = .none
    ) throws(W3C.JSONLD.Error) -> Self {
        let expanded = try active.expanding(value, property: "@included", loader: loader)
        guard let object = expanded.object else { return Self() }
        return try Self(object)
    }

    public func compacted(
        to active: W3C.JSONLD.Context.Active,
        loader: W3C.JSONLD.Context.Loader = .none
    ) throws(W3C.JSONLD.Error) -> Self {
        let expanded = try W3C.JSONLD.Context.Active().expanding(value, property: "@included", loader: loader)
        var compaction = W3C.JSONLD.Context.Active.Compaction(loader: loader)
        let compacted = try active.compacting(expanded, property: nil, &compaction)
        guard let object = compacted.object else { return Self() }
        return try Self(object)
    }
}
