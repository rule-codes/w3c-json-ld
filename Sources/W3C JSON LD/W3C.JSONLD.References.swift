extension W3C.JSONLD {

    // SOURCE: JSON-LD 1.1 Processing Algorithms and API, JsonLdOptions compactToRelative
    public enum References: Sendable, Hashable {
        case relativized
        case kept
    }
}
