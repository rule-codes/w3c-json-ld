public import W3C

extension W3C.JSONLD.Document {

    public enum Body: Sendable, Hashable {

        case node(W3C.JSONLD.Node)

        case graph([W3C.JSONLD.Node])
    }
}
