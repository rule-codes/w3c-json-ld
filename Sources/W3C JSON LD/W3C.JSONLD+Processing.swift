public import W3C

extension W3C.JSONLD {

    public static func expanded(
        _ document: IETF.RFC.`8259`.Value,
        base: String? = nil,
        context: Context? = nil,
        loader: Context.Loader = .none
    ) throws(Error) -> IETF.RFC.`8259`.Value {
        var active = Context.Active(base: base)
        if let context {
            active = try active.applying(context, loader: loader)
        }
        var result = try active.expanding(document, property: nil, loader: loader)
        if let object = result.object, object.keys == ["@graph"], let graph = object["@graph"] {
            result = graph
        }
        if result.isNull { return array([]) }
        return array(elements(result))
    }

    public static func compacted(
        _ document: IETF.RFC.`8259`.Value,
        to context: IETF.RFC.`8259`.Value,
        base: String? = nil,
        // SOURCE: JSON-LD 1.1 Processing Algorithms and API, JsonLdOptions compactArrays
        compactsArrays: Bool = true,
        loader: Context.Loader = .none
    ) throws(Error) -> IETF.RFC.`8259`.Value {
        let expanded = try expanded(document, base: base, loader: loader)
        let active = try Context.Active(base: base).applying(Context(context), loader: loader)
        var compaction = Context.Active.Compaction(loader: loader, compactsArrays: compactsArrays)
        var result = try active.compacting(expanded, property: nil, &compaction)
        if let items = result.array {
            if items.isEmpty {
                result = object([])
            } else {
                let graph = active.compact("@graph", at: .vocabulary)
                result = object([(key: graph, value: result)])
            }
        }
        guard let members = result.object, !members.isEmpty, context != object([]) else { return result }
        var written: [(key: String, value: IETF.RFC.`8259`.Value)] = [(key: "@context", value: context)]
        for member in members {
            written.append(member)
        }
        return object(written)
    }
}
