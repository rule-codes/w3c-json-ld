extension W3C.JSONLD {

    // SOURCE: JSON-LD 1.1 Processing Algorithms and API, JsonLdOptions compactArrays
    public enum Arrays: Sendable, Hashable {
        case compacted
        case kept
    }
}
