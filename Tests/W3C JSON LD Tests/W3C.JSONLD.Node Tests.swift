import Testing
import W3C_JSON_LD

enum `W3C.JSONLD.Node Tests` {}

extension `W3C.JSONLD.Node Tests` {
    @Suite struct Test {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
    }
}

extension `W3C.JSONLD.Node Tests` {

    static func expanded(_ text: String) throws(W3C.JSONLD.Error) -> W3C.JSONLD.Document {
        try W3C.JSONLD.Document(parsing: Array(text.utf8)).expanded()
    }

    static func text(_ document: W3C.JSONLD.Document) -> String {
        String(decoding: document.bytes, as: UTF8.self)
    }

    static func text(_ value: IETF.RFC.`8259`.Value) -> String {
        String(decoding: IETF.RFC.`8259`.Encode.encode(value), as: UTF8.self)
    }
}

extension `W3C.JSONLD.Node Tests`.Test.Unit {

    @Test
    func `expansion gives absolute keys, types and ids`() throws {
        let document = try `W3C.JSONLD.Node Tests`.expanded(
            ##"{"@context":{"@vocab":"https://schema.org/","@base":"https://rule.law/"},"@id":"#site","@type":"WebSite","name":"rule.law","publisher":{"@context":{"@vocab":"https://example.com/"},"@type":"Org"}}"##
        )
        #expect(
            `W3C.JSONLD.Node Tests`.text(document)
                == ##"{"@id":"https://rule.law/#site","@type":"https://schema.org/WebSite","https://schema.org/name":"rule.law","https://schema.org/publisher":{"@type":"https://example.com/Org"}}"##
        )
    }

    @Test
    func `keyword aliases become the id and types`() throws {
        let document = try `W3C.JSONLD.Node Tests`.expanded(
            #"{"@context":{"@vocab":"https://schema.org/","id":"@id","type":"@type"},"id":"https://a/","type":"Person"}"#
        )
        #expect(`W3C.JSONLD.Node Tests`.text(document) == #"{"@id":"https://a/","@type":"https://schema.org/Person"}"#)
    }

    @Test
    func `terms coerce types, languages and lists`() throws {
        let document = try `W3C.JSONLD.Node Tests`.expanded(
            #"{"@context":{"@language":"nl","url":{"@id":"https://schema.org/url","@type":"@id"},"kind":{"@id":"https://schema.org/kind","@type":"@vocab"},"date":{"@id":"https://schema.org/date","@type":"https://schema.org/Date"},"en":{"@id":"https://schema.org/en","@language":"en"},"steps":{"@id":"https://schema.org/steps","@container":"@list"},"@vocab":"https://schema.org/"},"url":"https://rule.law/","kind":"Free","date":"2026-11-10","en":"Law","name":"Wet","steps":["a","b"],"n":1}"#
        )
        #expect(
            `W3C.JSONLD.Node Tests`.text(document)
                == #"{"https://schema.org/url":{"@id":"https://rule.law/"},"https://schema.org/kind":{"@id":"https://schema.org/Free"},"https://schema.org/date":{"@value":"2026-11-10","@type":"https://schema.org/Date"},"https://schema.org/en":{"@value":"Law","@language":"en"},"https://schema.org/name":{"@value":"Wet","@language":"nl"},"https://schema.org/steps":{"@list":[{"@value":"a","@language":"nl"},{"@value":"b","@language":"nl"}]},"https://schema.org/n":1}"#
        )
    }

    @Test
    func `compaction writes terms against the given context`() throws {
        let document = try W3C.JSONLD.Document(
            parsing: Array(#"{"@context":{"s":"http://schema.org/"},"@type":"s:Person","s:name":"A"}"#.utf8)
        )
        let compacted = try document.compacted(to: .vocabulary("http://schema.org/"))
        #expect(
            `W3C.JSONLD.Node Tests`.text(compacted)
                == #"{"@context":{"@vocab":"http://schema.org/"},"@type":"Person","name":"A"}"#
        )
    }
}

extension `W3C.JSONLD.Node Tests`.Test.Unit {

    @Test
    func `compaction reaches ids, lists and the nodes in them`() throws {
        let document = try W3C.JSONLD.Document(
            parsing: Array(
                #"{"@id":"https://rule.law/a","http://schema.org/steps":{"@list":[{"@id":"https://rule.law/b"},"x"]}}"#.utf8
            )
        )
        let compacted = try W3C.JSONLD.Document(
            document.compacted(
                to: .definition(
                    .init(vocabulary: "http://schema.org/", terms: [.init("law", id: "https://rule.law/", prefix: true)])
                )
            )
        )
        #expect(compacted.nodes.first?.id == "law:a")
        #expect(compacted.nodes.first?["steps"].first?.list?.first?.node?.id == "law:b")
    }

    @Test
    func `compaction writes every node of a graph against the one context`() throws {
        let document = try W3C.JSONLD.Document(
            parsing: Array(#"[{"@type":"http://schema.org/A"},{"@type":"http://schema.org/B"}]"#.utf8)
        )
        #expect(
            `W3C.JSONLD.Node Tests`.text(try document.compacted(to: .vocabulary("http://schema.org/")))
                == #"{"@context":{"@vocab":"http://schema.org/"},"@graph":[{"@type":"A"},{"@type":"B"}]}"#
        )
    }

    @Test
    func `a list term does not wrap a value that is already a list`() throws {
        let document = try `W3C.JSONLD.Node Tests`.expanded(
            #"{"@context":{"steps":{"@id":"https://schema.org/steps","@container":"@list"}},"steps":{"@list":["a"]}}"#
        )
        #expect(`W3C.JSONLD.Node Tests`.text(document) == #"{"https://schema.org/steps":{"@list":["a"]}}"#)
    }
}

extension `W3C.JSONLD.Node Tests`.Test.`Edge Case` {

    @Test
    func `what only looks like a keyword expands to no IRI`() throws {
        let document = try `W3C.JSONLD.Node Tests`.expanded(
            #"{"@context":{"@vocab":"@v","id":"@id","to":{"@id":"https://a/to","@type":"@id"},"kind":{"@id":"https://a/kind","@type":"@vocab"},"odd":"https://a/odd"},"@id":"@i","to":"@r","kind":"@k","odd":"o","https://a/x":{"@value":"x","@type":"@y"},"https://a/n":{"id":"@j"}}"#
        )
        #expect(
            `W3C.JSONLD.Node Tests`.text(document)
                == #"{"https://a/to":{},"https://a/kind":{},"https://a/odd":"o","https://a/x":"x","https://a/n":{}}"#
        )
    }

    @Test
    func `keys that expand to no IRI are dropped`() throws {
        let document = try `W3C.JSONLD.Node Tests`.expanded(#"{"name":"A","https://schema.org/x":"B"}"#)
        #expect(`W3C.JSONLD.Node Tests`.text(document) == #"{"https://schema.org/x":"B"}"#)
    }

    @Test
    func `the subscript keeps order, replaces in place and removes on empty`() {
        var node = W3C.JSONLD.Node(properties: [.init("a", [.string("1")]), .init("b", [.string("2")])])
        node["a"] = [.string("3")]
        node["c"] = [.string("4")]
        node["b"] = []
        #expect(node.properties.map(\.key) == ["a", "c"])
        #expect(node["a"] == [.string("3")])
        #expect(node["missing"].isEmpty)
    }
}

extension `W3C.JSONLD.Node Tests`.Test.Unit {

    @Test
    func `compaction shortens the type of a value and drops the context's own language`() throws {
        let document = try W3C.JSONLD.Document(
            parsing: Array(
                #"{"https://schema.org/date":{"@value":"2026","@type":"https://schema.org/Date"},"https://schema.org/name":[{"@value":"Wet","@language":"nl"},{"@value":"Law","@language":"en"}]}"#.utf8
            )
        )
        let context = W3C.JSONLD.Context.definition(.init(vocabulary: "https://schema.org/", language: try .init("nl")))
        #expect(
            `W3C.JSONLD.Node Tests`.text(try document.compacted(to: context))
                == #"{"@context":{"@vocab":"https://schema.org/","@language":"nl"},"date":{"@value":"2026","@type":"Date"},"name":["Wet",{"@value":"Law","@language":"en"}]}"#
        )
    }

    @Test
    func `the type of a value expands against the vocabulary and a typed value takes no language`() throws {
        let document = try `W3C.JSONLD.Node Tests`.expanded(
            #"{"@context":{"@vocab":"https://schema.org/","@language":"nl"},"date":{"@value":"2026","@type":"Date"},"free":true}"#
        )
        #expect(
            `W3C.JSONLD.Node Tests`.text(document)
                == #"{"https://schema.org/date":{"@value":"2026","@type":"https://schema.org/Date"},"https://schema.org/free":true}"#
        )
    }

    @Test
    func `two names of one IRI expand to one property`() throws {
        let document = try `W3C.JSONLD.Node Tests`.expanded(
            #"{"@context":{"a":"https://schema.org/name","b":"https://schema.org/name"},"a":"x","b":"y"}"#
        )
        #expect(`W3C.JSONLD.Node Tests`.text(document) == #"{"https://schema.org/name":["x","y"]}"#)
    }

    @Test
    func `every node of a graph expands against the one context`() throws {
        let document = try `W3C.JSONLD.Node Tests`.expanded(
            #"{"@context":{"@vocab":"https://schema.org/"},"@graph":[{"@type":"A"},{"@type":"B"}]}"#
        )
        #expect(
            `W3C.JSONLD.Node Tests`.text(document)
                == #"{"@graph":[{"@type":"https://schema.org/A"},{"@type":"https://schema.org/B"}]}"#
        )
    }

    @Test
    func `a list term wraps several values of which one is a list`() throws {
        let document = try `W3C.JSONLD.Node Tests`.expanded(
            #"{"@context":{"steps":{"@id":"https://schema.org/steps","@container":"@list"}},"steps":["a",{"@list":["b"]}]}"#
        )
        #expect(
            `W3C.JSONLD.Node Tests`.text(document) == #"{"https://schema.org/steps":{"@list":["a",{"@list":["b"]}]}}"#
        )
    }
}

extension `W3C.JSONLD.Node Tests`.Test.`Edge Case` {

    @Test
    func `properties of a null term are dropped`() throws {
        let document = try `W3C.JSONLD.Node Tests`.expanded(
            #"{"@context":{"@vocab":"https://schema.org/","note":null},"note":"x","name":"A"}"#
        )
        #expect(`W3C.JSONLD.Node Tests`.text(document) == #"{"https://schema.org/name":"A"}"#)
    }

    @Test
    func `an id beside an alias of it is refused`() {
        #expect(throws: W3C.JSONLD.Error.keyword("@id")) {
            try `W3C.JSONLD.Node Tests`.expanded(
                #"{"@context":{"id":"@id"},"id":"https://b.example/","@id":"https://a.example/","https://schema.org/name":"A"}"#
            )
        }
    }

    @Test
    func `an empty value removes every property of that name`() {
        var node = W3C.JSONLD.Node(
            properties: [.init("a", [.string("1")]), .init("b", [.string("2")]), .init("a", [.string("3")])]
        )
        node["a"] = []
        #expect(node.properties == [.init("b", [.string("2")])])
        node["c"] = []
        #expect(node.properties.map(\.key) == ["b"])
    }
}

extension `W3C.JSONLD.Node Tests`.Test.Unit {

    @Test(arguments: [
        (#"{"@id":"https://a.example/"}"#, #"{"@graph":[]}"#),
        (
            #"{"@context":{"t":{"@id":"https://a.example/t","@type":"x:d"},"x":"https://a.example/x/"},"t":1}"#,
            #"{"https://a.example/t":{"@value":1,"@type":"https://a.example/x/d"}}"#
        ),
        (#"{"@context":{"@language":"nl"},"https://a.example/n":1}"#, #"{"https://a.example/n":1}"#),
        (
            #"{"@context":{"a":{"@id":"https://a.example/a","@type":"@vocab"}},"a":"https://b.example/"}"#,
            #"{"https://a.example/a":{"@id":"https://b.example/"}}"#
        ),
        (
            #"{"@context":{"@vocab":"https://a.example/","ignored":"@ignored"},"ignored":"v"}"#,
            #"{"https://a.example/ignored":"v"}"#
        ),
        (
            #"{"@context":[{"id":"@id"},{"url":"id"}],"url":"https://a.example/","https://a.example/n":"v"}"#,
            #"{"@id":"https://a.example/","https://a.example/n":"v"}"#
        ),
        (
            #"{"@context":{"b":"_:b"},"@type":"b:c"}"#,
            #"{"@type":"_:bc"}"#
        ),
    ])
    func `expansion follows the standard`(text: String, expected: String) throws {
        let document = try `W3C.JSONLD.Node Tests`.expanded(text)
        #expect(`W3C.JSONLD.Node Tests`.text(document) == expected)
    }

    @Test
    func `relative IRIs are resolved against the base given`() throws {
        let document = try W3C.JSONLD.Document(
            parsing: Array(#"{"@context":{"@vocab":""},"@id":"a","@type":"T","p":"v"}"#.utf8)
        ).expanded(base: "https://a.example/d")
        #expect(
            `W3C.JSONLD.Node Tests`.text(document)
                == #"{"@id":"https://a.example/a","@type":"https://a.example/dT","https://a.example/dp":"v"}"#
        )
    }

    @Test(arguments: [
        (#"{"@context":{"a":"@nest"},"a":{"https://a.example/n":"v"}}"#, #"{"https://a.example/n":"v"}"#),
        (
            #"{"@context":{"j":{"@id":"https://a.example/j","@type":"@json"}},"j":{"k":[1,null]}}"#,
            #"{"https://a.example/j":{"@value":{"k":[1,null]},"@type":"@json"}}"#
        ),
        (
            #"{"@context":{"l":{"@id":"https://a.example/l","@container":"@language"}},"l":{"en":"x"}}"#,
            #"{"https://a.example/l":{"@value":"x","@language":"en"}}"#
        ),
        (
            #"{"@context":{"r":{"@reverse":"https://a.example/r"}},"@id":"https://a.example/a","r":{"@id":"https://a.example/b"}}"#,
            #"{"@id":"https://a.example/a","@reverse":{"https://a.example/r":{"@id":"https://a.example/b"}}}"#
        ),
    ])
    func `containers, nesting, reverse properties and JSON literals expand`(text: String, expected: String) throws {
        let document = try `W3C.JSONLD.Node Tests`.expanded(text)
        #expect(`W3C.JSONLD.Node Tests`.text(document) == expected)
    }

    @Test
    func `a protected term may not be redefined`() {
        #expect(throws: W3C.JSONLD.Error.keyword("@protected")) {
            try `W3C.JSONLD.Node Tests`.expanded(
                #"{"@context":[{"@protected":true,"a":"https://a.example/a"},{"a":"https://a.example/b"}],"a":"v"}"#
            )
        }
    }

    @Test
    func `compaction writes a coerced value bare and one node alone`() throws {
        let text =
            #"{"@context":{"d":{"@id":"https://a.example/d","@type":"https://a.example/D"},"r":{"@id":"https://a.example/r","@type":"@id"}},"d":"1","r":"https://b.example/"}"#
        let document = try W3C.JSONLD.Document(parsing: Array(text.utf8))
        let context = try #require(document.context)
        #expect(`W3C.JSONLD.Node Tests`.text(try document.compacted(to: context)) == text)
    }
}

extension `W3C.JSONLD.Node Tests` {

    static func compacted(
        _ document: String,
        to context: String,
        base: String? = nil,
        references: W3C.JSONLD.References = .relativized
    ) throws -> String {
        let value = try W3C.JSONLD.compacted(
            IETF.RFC.`8259`.Decode.parse(document.utf8.map { Byte(bitPattern: $0) }),
            to: IETF.RFC.`8259`.Decode.parse(context.utf8.map { Byte(bitPattern: $0) }),
            base: base,
            references: references
        )
        return text(value)
    }
}

extension `W3C.JSONLD.Node Tests`.Test.`Edge Case` {

    @Test
    func `a string without a language is not written bare under a default language`() throws {
        let compacted = try `W3C.JSONLD.Node Tests`.compacted(
            #"{"https://schema.org/name":"Law"}"#,
            to: #"{"@vocab":"https://schema.org/","@language":"nl"}"#
        )
        #expect(compacted == #"{"@context":{"@vocab":"https://schema.org/","@language":"nl"},"name":{"@value":"Law"}}"#)
    }

    @Test
    func `a term is chosen by the type or language of its value`() throws {
        let compacted = try `W3C.JSONLD.Node Tests`.compacted(
            #"{"https://a/date":{"@value":"x","@type":"https://a/Text"},"https://a/name":{"@value":"Wet","@language":"nl"}}"#,
            to: #"{"date":{"@id":"https://a/date","@type":"https://a/Date"},"name":{"@id":"https://a/name","@language":"en"}}"#
        )
        #expect(
            compacted.hasSuffix(
                #""https://a/date":{"@value":"x","@type":"https://a/Text"},"https://a/name":{"@value":"Wet","@language":"nl"}}"#
            )
        )
    }

    @Test
    func `a value object without a language takes none from the context`() throws {
        let document = try `W3C.JSONLD.Node Tests`.expanded(
            #"{"@context":{"@language":"nl","n":"https://a/n"},"n":{"@value":"text"}}"#
        )
        #expect(`W3C.JSONLD.Node Tests`.text(document) == #"{"https://a/n":"text"}"#)
    }

    @Test
    func `the base of the document shortens no IRI where references are kept`() throws {
        let document = #"{"@id":"https://a/b/c","https://a/p":1}"#
        let relativized = try `W3C.JSONLD.Node Tests`.compacted(document, to: "{}", base: "https://a/b/d")
        let kept = try `W3C.JSONLD.Node Tests`.compacted(document, to: "{}", base: "https://a/b/d", references: .kept)
        let stated = try `W3C.JSONLD.Node Tests`.compacted(
            document,
            to: #"{"@base":"https://a/b/e"}"#,
            base: "https://a/b/d",
            references: .kept
        )
        #expect(relativized == #"{"@id":"c","https://a/p":1}"#)
        #expect(kept == document)
        #expect(stated == #"{"@context":{"@base":"https://a/b/e"},"@id":"c","https://a/p":1}"#)
    }
}
