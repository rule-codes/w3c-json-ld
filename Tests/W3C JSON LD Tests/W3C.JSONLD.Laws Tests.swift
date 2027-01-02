import Testing
import W3C_JSON_LD
import W3C_JSON_LD_Test_Support

@Suite struct `W3C.JSONLD.Laws Tests` {
    struct Defined: W3C.JSONLD.Representable {
        static var context: W3C.JSONLD.Context { .vocabulary("https://example.com/") }

        var node: W3C.JSONLD.Node {
            var node = W3C.JSONLD.Node(id: "https://example.com/a", types: ["Person"])
            node["name"] = [.string("A")]
            return node
        }
    }

    struct Empty: W3C.JSONLD.Representable {
        static var context: W3C.JSONLD.Context { .vocabulary("https://example.com/") }

        var node: W3C.JSONLD.Node { W3C.JSONLD.Node() }
    }

    struct Undefined: W3C.JSONLD.Representable {
        static var context: W3C.JSONLD.Context { .definition(.init()) }

        var node: W3C.JSONLD.Node {
            var node = W3C.JSONLD.Node(types: ["https://example.com/Person"])
            node["name"] = [.string("A")]
            return node
        }
    }

    @Test
    func `the context of a representable type defines every term of its node`() throws {
        #expect(try W3C.JSONLD.Laws.terms(Defined()))
        #expect(try W3C.JSONLD.Laws.terms(Empty()))
    }

    @Test
    func `a property the context does not define breaks the law`() throws {
        #expect(try !W3C.JSONLD.Laws.terms(Undefined()))
    }
}
