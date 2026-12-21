public import W3C

extension W3C.JSONLD {

    public enum Context: Sendable, Hashable {

        case null

        case iri(String)

        case definition(Definition)

        case list([Context])
    }
}

extension W3C.JSONLD.Context {

    public static func vocabulary(_ iri: String) -> Self {
        .definition(Definition(vocabulary: iri))
    }
}
