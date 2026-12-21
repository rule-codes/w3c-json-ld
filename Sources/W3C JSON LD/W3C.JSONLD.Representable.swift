public import W3C

extension W3C.JSONLD {

    public protocol Representable {

        static var context: W3C.JSONLD.Context { get }

        var node: W3C.JSONLD.Node { get }
    }
}
