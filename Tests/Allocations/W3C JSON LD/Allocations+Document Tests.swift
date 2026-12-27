#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Testing
    import W3C_JSON_LD

    extension Allocations {

        struct Work: W3C.JSONLD.Representable {
            static var context: W3C.JSONLD.Context { .iri("https://schema.org") }
            var node: W3C.JSONLD.Node { W3C.JSONLD.Node(id: "https://a.example/") }
        }

        struct Place: W3C.JSONLD.Representable {
            static var context: W3C.JSONLD.Context { .null }
            var node: W3C.JSONLD.Node { W3C.JSONLD.Node(id: "https://b.example/") }
        }

        static let document = Array(#"{"@context":"https://schema.org","@type":"A","name":["a","b"]}"#.utf8)

        @Test
        func `Document init of a value by hand`() {
            Self.record("W3C.JSONLD.Document.init(_: Value)", expected: 0) {
                Benchmark.consume(W3C.JSONLD.Document(Work()))
            }
        }

        @Test
        func `Document init of a graph of values by hand`() {
            Self.record("W3C.JSONLD.Document.init(graph:)", expected: 4) {
                Benchmark.consume(W3C.JSONLD.Document(graph: Work(), Place()))
            }
        }

        @Test
        func `Document init by parsing by hand`() {
            Self.record("W3C.JSONLD.Document.init(parsing:)", expected: 13) {
                do { Benchmark.consume(try W3C.JSONLD.Document(parsing: Self.document)) } catch {}
            }
        }

        @Test
        func `Value of a number by hand`() throws {
            let number = try #require(W3C.JSONLD.Document(parsing: Array(#"{"n":1}"#.utf8)).nodes.first?["n"].first?.literal?.number)
            Self.record("W3C.JSONLD.Value.number(_:)", expected: 0) {
                Benchmark.consume(W3C.JSONLD.Value.number(number))
            }
        }
    }
#endif
