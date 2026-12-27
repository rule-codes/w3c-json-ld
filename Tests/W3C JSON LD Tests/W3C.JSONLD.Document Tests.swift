import Testing
import W3C_JSON_LD

enum `W3C.JSONLD.Document Tests` {}

extension `W3C.JSONLD.Document Tests` {
    @Suite struct Test {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
    }
}

extension `W3C.JSONLD.Document Tests` {

    static func text(_ document: W3C.JSONLD.Document) -> String {
        String(decoding: document.bytes, as: UTF8.self)
    }

    static func parse(_ text: String) throws(W3C.JSONLD.Error) -> W3C.JSONLD.Document {
        try W3C.JSONLD.Document(parsing: Array(text.utf8))
    }

    static func reading(_ text: String) -> W3C.JSONLD.Error? {
        do throws(W3C.JSONLD.Error) {
            _ = try parse(text)
            return nil
        } catch {
            return error
        }
    }
}

extension `W3C.JSONLD.Document Tests`.Test.Unit {

    @Test
    func `one node writes one object with context, id and type first`() {
        let node = W3C.JSONLD.Node(
            id: "https://rule.law/#site",
            types: ["WebSite"],
            properties: [.init("name", [.string("rule.law")]), .init("inLanguage", [.string("nl")])]
        )
        let document = W3C.JSONLD.Document(node, context: .iri("https://schema.org"))
        #expect(
            `W3C.JSONLD.Document Tests`.text(document)
                == #"{"@context":"https://schema.org","@id":"https://rule.law/#site","@type":"WebSite","name":"rule.law","inLanguage":"nl"}"#
        )
    }

    @Test
    func `one value is written bare, several as an array, none not at all`() {
        let node = W3C.JSONLD.Node(
            types: ["Thing", "Product"],
            properties: [
                .init("name", [.string("a")]),
                .init("sameAs", [.string("x"), .string("y")]),
                .init("image", []),
            ]
        )
        #expect(
            `W3C.JSONLD.Document Tests`.text(W3C.JSONLD.Document(node))
                == #"{"@type":["Thing","Product"],"name":"a","sameAs":["x","y"]}"#
        )
    }

    @Test
    func `several nodes are written as a graph under one context`() {
        let document = W3C.JSONLD.Document(
            graph: [W3C.JSONLD.Node(types: ["Organization"]), W3C.JSONLD.Node(types: ["WebSite"])],
            context: .iri("https://schema.org")
        )
        #expect(
            `W3C.JSONLD.Document Tests`.text(document)
                == #"{"@context":"https://schema.org","@graph":[{"@type":"Organization"},{"@type":"WebSite"}]}"#
        )
    }

    @Test
    func `bytes that are not contiguous are read like contiguous ones`() throws {
        let text = #"{"@type":"Thing","name":"a"}"#
        let bytes = Array(text.utf8.reversed()).reversed() as ReversedCollection<[UInt8]>
        #expect(try W3C.JSONLD.Document(parsing: bytes) == `W3C.JSONLD.Document Tests`.parse(text))
    }

    @Test
    func `a document reads back as it was written`() throws {
        let text =
            #"{"@context":{"@vocab":"https://schema.org/","@language":"nl"},"@id":"_:b0","@type":"Book","name":"Wet","author":{"@type":"Person","name":"A"},"position":3,"free":true,"tags":{"@list":["a","b"]},"note":{"@value":"x","@language":"en"},"date":{"@value":"2026-11-10","@type":"Date"}}"#
        let document = try `W3C.JSONLD.Document Tests`.parse(text)
        #expect(`W3C.JSONLD.Document Tests`.text(document) == text)
    }

    @Test
    func `numbers keep the text they were written as`() throws {
        let document = try `W3C.JSONLD.Document Tests`.parse(#"{"price":1.50,"count":1e2}"#)
        #expect(`W3C.JSONLD.Document Tests`.text(document) == #"{"price":1.50,"count":1e2}"#)
    }

    @Test
    func `a top-level graph object reads as a graph`() throws {
        let document = try `W3C.JSONLD.Document Tests`.parse(
            #"{"@context":"https://schema.org","@graph":[{"@type":"A"},{"@type":"B"}]}"#
        )
        #expect(document.context == .iri("https://schema.org"))
        #expect(document.nodes.map(\.types) == [["A"], ["B"]])
    }

    @Test
    func `a top-level array reads as a graph and is written with @graph`() throws {
        let document = try `W3C.JSONLD.Document Tests`.parse(
            #"[{"@context":"https://schema.org","@type":"A"},{"@type":"B"}]"#
        )
        #expect(document.context == nil)
        #expect(
            `W3C.JSONLD.Document Tests`.text(document)
                == #"{"@graph":[{"@context":"https://schema.org","@type":"A"},{"@type":"B"}]}"#
        )
    }

    @Test
    func `values of different representable types share one context when equal`() {
        struct A: W3C.JSONLD.Representable {
            static var context: W3C.JSONLD.Context { .iri("https://schema.org") }
            var node: W3C.JSONLD.Node { W3C.JSONLD.Node(types: ["A"]) }
        }
        struct B: W3C.JSONLD.Representable {
            static var context: W3C.JSONLD.Context { .iri("https://schema.org") }
            var node: W3C.JSONLD.Node { W3C.JSONLD.Node(types: ["B"]) }
        }
        struct C: W3C.JSONLD.Representable {
            static var context: W3C.JSONLD.Context { .vocabulary("https://example.com/") }
            var node: W3C.JSONLD.Node { W3C.JSONLD.Node(types: ["C"]) }
        }
        #expect(W3C.JSONLD.Document(graph: A(), B()).context == .iri("https://schema.org"))
        let mixed = W3C.JSONLD.Document(graph: A(), C())
        #expect(mixed.context == nil)
        #expect(mixed.nodes.map(\.context) == [.iri("https://schema.org"), .vocabulary("https://example.com/")])
    }
}

extension `W3C.JSONLD.Document Tests`.Test.Unit {

    @Test
    func `a context with terms and a list of contexts reads back as it was written`() throws {
        let text =
            #"{"@context":["https://schema.org",{"@base":"https://rule.law/","a":"https://a.example/","b":null,"c":{"@id":"https://c.example/","@type":"@id","@container":"@set","@language":"nl","@prefix":false}}],"@type":"A","d":{"@value":"x","@language":"ar","@direction":"rtl"},"e":{"@value":"y","@direction":"ltr"}}"#
        let document = try `W3C.JSONLD.Document Tests`.parse(text)
        #expect(`W3C.JSONLD.Document Tests`.text(document) == text)
    }

    @Test
    func `a representable value is one node under its type's context`() {
        struct A: W3C.JSONLD.Representable {
            static var context: W3C.JSONLD.Context { .iri("https://schema.org") }
            var node: W3C.JSONLD.Node { W3C.JSONLD.Node(types: ["A"]) }
        }
        #expect(
            `W3C.JSONLD.Document Tests`.text(W3C.JSONLD.Document(A())) == #"{"@context":"https://schema.org","@type":"A"}"#
        )
    }

    @Test
    func `a value gives what it holds and nothing else`() throws {
        let node = try #require(
            try `W3C.JSONLD.Document Tests`.parse(#"{"n":1,"b":true,"s":"x","l":{"@list":[]},"o":{"@type":"A"}}"#).nodes.first
        )
        #expect(node["n"].first?.literal?.number?.double == 1)
        #expect(node["b"].first?.literal?.bool == true)
        #expect(node["s"].first?.literal?.number == nil)
        #expect(node["s"].first?.literal?.bool == nil)
        #expect(node["l"].first?.list == [])
        #expect(node["o"].first?.node?.types == ["A"])
        #expect(node["s"].first?.node == nil)
        #expect(node["s"].first?.list == nil)
    }
}

extension `W3C.JSONLD.Document Tests`.Test.`Edge Case` {

    @Test
    func `plain value objects, nulls, nested arrays and sets read as plain values`() throws {
        let document = try `W3C.JSONLD.Document Tests`.parse(
            #"{"a":{"@value":"x"},"b":null,"c":{"@value":null},"d":[["y"],[{"@set":["z"]}]]}"#
        )
        #expect(`W3C.JSONLD.Document Tests`.text(document) == #"{"a":"x","d":["y","z"]}"#)
    }

    @Test
    func `keys that only look like keywords are ignored`() throws {
        let document = try `W3C.JSONLD.Document Tests`.parse(#"{"@foo":1,"name":"a"}"#)
        #expect(`W3C.JSONLD.Document Tests`.text(document) == #"{"name":"a"}"#)
    }

    @Test(arguments: [
        (#"{"@reverse":{}}"#, "@reverse"),
        (#"{"@included":[]}"#, "@included"),
        (#"{"@nest":{}}"#, "@nest"),
        (#"{"@index":"a"}"#, "@index"),
        (#"{"a":{"@value":{"x":1},"@type":"@json"}}"#, "@json"),
        (#"{"@id":"x","@graph":[]}"#, "@graph"),
        (#"{"@context":{"@protected":true}}"#, "@protected"),
        (#"{"@context":{"@import":"x"}}"#, "@import"),
        (#"{"@context":{"@direction":"ltr"}}"#, "@direction"),
        (#"{"@context":{"a":{"@id":"x","@container":"@index"}}}"#, "@container"),
        (#"{"@context":{"a":{"@id":"x","@context":{}}}}"#, "@context"),
    ])
    func `keywords out of scope are refused as unsupported`(text: String, keyword: String) {
        #expect(`W3C.JSONLD.Document Tests`.reading(text) == .unsupported(keyword))
    }

    @Test(arguments: [
        (#"{"@id":3}"#, "@id"),
        (#"{"@type":[1]}"#, "@type"),
        (#"{"a":{"@value":"x","@language":"not a tag"}}"#, "@language"),
        (#"{"a":{"@value":"x","@direction":"up"}}"#, "@direction"),
        (#"{"a":{"@value":"x","@type":"T","@language":"en"}}"#, "@type"),
        (#"{"@context":3}"#, "@context"),
    ])
    func `malformed keywords are refused`(text: String, keyword: String) {
        #expect(`W3C.JSONLD.Document Tests`.reading(text) == .keyword(keyword))
    }

    @Test
    func `text that is not a JSON object or array is refused`() {
        #expect(`W3C.JSONLD.Document Tests`.reading(#""text""#) == .document)
        guard case .json = `W3C.JSONLD.Document Tests`.reading(#"{"a":}"#) else {
            Issue.record("malformed JSON should fail as JSON")
            return
        }
    }
}

extension `W3C.JSONLD.Document Tests`.Test.Unit {

    @Test
    func `a document's context is written before the context of its one node`() {
        let node = W3C.JSONLD.Node(types: ["A"], context: .vocabulary("https://a.example/"))
        #expect(
            `W3C.JSONLD.Document Tests`.text(W3C.JSONLD.Document(node, context: .iri("https://schema.org")))
                == #"{"@context":["https://schema.org",{"@vocab":"https://a.example/"}],"@type":"A"}"#
        )
    }

    @Test
    func `nodes under different contexts keep their own context after that of their type`() {
        struct A: W3C.JSONLD.Representable {
            static var context: W3C.JSONLD.Context { .iri("https://schema.org") }
            var node: W3C.JSONLD.Node { W3C.JSONLD.Node(types: ["A"], context: .vocabulary("https://a.example/")) }
        }
        struct B: W3C.JSONLD.Representable {
            static var context: W3C.JSONLD.Context { .null }
            var node: W3C.JSONLD.Node { W3C.JSONLD.Node(types: ["B"]) }
        }
        #expect(
            `W3C.JSONLD.Document Tests`.text(W3C.JSONLD.Document(graph: A(), B()))
                == #"{"@graph":[{"@context":["https://schema.org",{"@vocab":"https://a.example/"}],"@type":"A"},{"@context":null,"@type":"B"}]}"#
        )
    }

    @Test
    func `typed and marked values read back as they were written`() throws {
        let text =
            #"{"@context":[null,{"@vocab":"https://schema.org/"}],"@type":["A","B"],"n":{"@value":1.50,"@type":"T"},"b":{"@value":true,"@type":"T"},"l":{"@list":[1,{"@type":"C"}]}}"#
        let document = try `W3C.JSONLD.Document Tests`.parse(text)
        #expect(`W3C.JSONLD.Document Tests`.text(document) == text)
    }

    @Test
    func `a term with an IRI alone is written as text and an empty one as null`() {
        let context = W3C.JSONLD.Context.definition(
            .init(terms: [.init("a", id: "https://a.example/"), .init("b", id: nil), .init("c", id: nil, prefix: true)])
        )
        #expect(
            `W3C.JSONLD.Document Tests`.text(W3C.JSONLD.Document(graph: [], context: context))
                == #"{"@context":{"a":"https://a.example/","b":null,"c":{"@prefix":true}},"@graph":[]}"#
        )
    }

    @Test
    func `version 1.1 is accepted and not kept`() throws {
        let document = try `W3C.JSONLD.Document Tests`.parse(#"{"@context":{"@version":1.1,"@vocab":"https://schema.org/"}}"#)
        #expect(document.context == .vocabulary("https://schema.org/"))
    }

    @Test
    func `nulls in a graph are left out and nested arrays are read in order`() throws {
        let document = try `W3C.JSONLD.Document Tests`.parse(#"{"@graph":[null,{"@type":"A"},[{"@type":"B"}]]}"#)
        #expect(document.nodes.map(\.types) == [["A"], ["B"]])
        #expect(document.context == nil)
    }
}

extension `W3C.JSONLD.Document Tests`.Test.`Edge Case` {

    @Test(arguments: [
        (#"{"@context":{"@base":3}}"#, "@base"),
        (#"{"@context":{"@vocab":3}}"#, "@vocab"),
        (#"{"@context":{"@language":3}}"#, "@language"),
        (#"{"@context":{"@version":1.0}}"#, "@version"),
        (#"{"@context":{"a":{"@id":3}}}"#, "@id"),
        (#"{"@context":{"a":{"@type":3}}}"#, "@type"),
        (#"{"@context":{"a":{"@language":3}}}"#, "@language"),
        (#"{"@context":{"a":{"@prefix":3}}}"#, "@prefix"),
        (#"{"@context":{"a":{}}}"#, "a"),
        (#"{"@context":{"a":3}}"#, "a"),
        (#"{"@type":3}"#, "@type"),
        (#"{"@graph":[3]}"#, "@graph"),
        (#"{"a":{"@value":"x","name":"y"}}"#, "name"),
        (#"{"a":{"@value":"x","@type":"T","@direction":"ltr"}}"#, "@type"),
        (#"{"a":{"@list":[],"name":"y"}}"#, "@list"),
        (#"{"a":{"@set":[],"name":"y"}}"#, "@set"),
    ])
    func `keywords with a value they may not have are refused`(text: String, keyword: String) {
        #expect(`W3C.JSONLD.Document Tests`.reading(text) == .keyword(keyword))
    }

    @Test
    func `an index beside a value is refused as unsupported`() {
        #expect(`W3C.JSONLD.Document Tests`.reading(#"{"a":{"@value":"x","@index":"i"}}"#) == .unsupported("@index"))
    }

    @Test
    func `malformed JSON is refused alike in bytes that are not contiguous`() throws {
        let text = #"{"a":}"#
        let bytes = Array(text.utf8.reversed()).reversed() as ReversedCollection<[UInt8]>
        let expected = try #require(`W3C.JSONLD.Document Tests`.reading(text))
        #expect(throws: expected) { try W3C.JSONLD.Document(parsing: bytes) }
    }

    @Test
    func `a node holds no literal and a literal holds its text`() {
        #expect(W3C.JSONLD.Value.reference("a").literal == nil)
        #expect(W3C.JSONLD.Value.string("x").literal?.string == "x")
    }
}
