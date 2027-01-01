import Testing
import W3C_JSON_LD

enum `W3C.JSONLD.Context.Active Tests` {}

extension `W3C.JSONLD.Context.Active Tests` {
    @Suite struct Test {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
    }
}

extension `W3C.JSONLD.Context.Active Tests` {

    static func active(_ text: String) throws(W3C.JSONLD.Error) -> W3C.JSONLD.Context.Active {
        let document = try W3C.JSONLD.Document(parsing: Array(("{\"@context\":" + text + "}").utf8))
        return try W3C.JSONLD.Context.Active().applying(document.context ?? .null)
    }
}

extension `W3C.JSONLD.Context.Active Tests`.Test.Unit {

    @Test
    func `terms, prefixes and the vocabulary expand keys and types`() throws {
        let active = try `W3C.JSONLD.Context.Active Tests`.active(
            #"{"@vocab":"https://schema.org/","foaf":"http://xmlns.com/foaf/0.1/","nick":"foaf:nick"}"#
        )
        #expect(active.expand("name", at: .vocabulary) == "https://schema.org/name")
        #expect(active.expand("foaf:knows", at: .vocabulary) == "http://xmlns.com/foaf/0.1/knows")
        #expect(active.expand("nick", at: .vocabulary) == "http://xmlns.com/foaf/0.1/nick")
        #expect(active.expand("https://example.com/x", at: .vocabulary) == "https://example.com/x")
        #expect(active.expand("_:b0", at: .vocabulary) == "_:b0")
    }

    @Test
    func `document positions resolve against the base and ignore terms`() throws {
        let active = try `W3C.JSONLD.Context.Active Tests`.active(
            #"{"@base":"https://rule.law/apps/","@vocab":"https://schema.org/","home":"https://example.com/"}"#
        )
        #expect(active.expand("../about#org", at: .document) == "https://rule.law/about#org")
        #expect(active.expand("home", at: .document) == "https://rule.law/apps/home")
    }

    @Test
    func `compaction prefers a term, then a vocabulary name, then the shortest compact IRI`() throws {
        let active = try `W3C.JSONLD.Context.Active Tests`.active(
            #"{"@vocab":"https://schema.org/","fullName":"https://schema.org/name","s":"https://schema.org/","foaf":"http://xmlns.com/foaf/0.1/"}"#
        )
        #expect(active.compact("https://schema.org/name", at: .vocabulary) == "fullName")
        #expect(active.compact("https://schema.org/author", at: .vocabulary) == "author")
        #expect(active.compact("http://xmlns.com/foaf/0.1/knows", at: .vocabulary) == "foaf:knows")
        #expect(active.compact("https://schema.org/author", at: .document) == "s:author")
        #expect(active.compact("https://example.com/x", at: .vocabulary) == "https://example.com/x")
    }

    @Test
    func `a relative context is looked up from the document or context that names it, whatever its base`() throws {
        let loader = W3C.JSONLD.Context.Loader { iri in
            switch iri {
            case "https://example.com/a/outer": .iri("b/inner")
            case "https://example.com/a/b/inner": .vocabulary("https://schema.org/")
            default: nil
            }
        }
        let active = W3C.JSONLD.Context.Active(base: "https://example.com/a/document")
        let based = try active.applying(.definition(.init(base: "https://other.example/")))
        #expect(try based.applying(.iri("outer"), loader: loader).vocabulary == "https://schema.org/")
        #expect(try based.applying(.iri("outer"), loader: loader).base == "https://other.example/")
        #expect(try based.applying(.null).base == "https://example.com/a/document")
    }

    @Test
    func `remote contexts come only from the loader`() throws {
        let loader = W3C.JSONLD.Context.Loader { iri in
            iri == "https://schema.org" ? .vocabulary("http://schema.org/") : nil
        }
        let active = try W3C.JSONLD.Context.Active().applying(.iri("https://schema.org"), loader: loader)
        #expect(active.vocabulary == "http://schema.org/")
        #expect(throws: W3C.JSONLD.Error.context("https://example.com/c")) {
            try W3C.JSONLD.Context.Active().applying(.iri("https://example.com/c"), loader: loader)
        }
    }
}

extension `W3C.JSONLD.Context.Active Tests`.Test.Unit {

    @Test
    func `compaction takes the shortest of several terms or compact IRIs, then the first by name`() throws {
        let active = try `W3C.JSONLD.Context.Active Tests`.active(
            #"{"name":"https://schema.org/name","nm":"https://schema.org/name","am":"https://schema.org/name","s":"https://schema.org/","schema":"https://schema.org/"}"#
        )
        #expect(active.compact("https://schema.org/name", at: .vocabulary) == "am")
        #expect(active.compact("https://schema.org/author", at: .vocabulary) == "s:author")
    }

    @Test
    func `merged loaders answer from the first that knows the context`() throws {
        let first = W3C.JSONLD.Context.Loader { iri in iri == "a" ? .vocabulary("https://one.example/") : nil }
        let second = W3C.JSONLD.Context.Loader { _ in .vocabulary("https://two.example/") }
        let loader = W3C.JSONLD.Context.Loader.merging([first, second])
        #expect(try W3C.JSONLD.Context.Active().applying(.iri("a"), loader: loader).vocabulary == "https://one.example/")
        #expect(try W3C.JSONLD.Context.Active().applying(.iri("b"), loader: loader).vocabulary == "https://two.example/")
        #expect(W3C.JSONLD.Context.Loader.merging([]).load("a") == nil)
        #expect(throws: W3C.JSONLD.Error.context("a")) {
            try W3C.JSONLD.Context.Active().applying(.iri("a"))
        }
    }

    @Test
    func `a term without an id takes its IRI from the vocabulary`() throws {
        let active = try `W3C.JSONLD.Context.Active Tests`.active(
            #"{"@vocab":"https://schema.org/","date":{"@type":"https://schema.org/Date"}}"#
        )
        #expect(active.expand("date", at: .vocabulary) == "https://schema.org/date")
    }

    @Test
    func `a scheme may hold digits, plus, minus and period`() throws {
        let active = try `W3C.JSONLD.Context.Active Tests`.active(#"{"@base":"https://rule.law/apps/"}"#)
        #expect(active.expand("a1+b-c.d:x", at: .document) == "a1+b-c.d:x")
    }
}

extension `W3C.JSONLD.Context.Active Tests`.Test.`Edge Case` {

    @Test
    func `a term ending without a delimiter is not a prefix unless marked`() throws {
        let active = try `W3C.JSONLD.Context.Active Tests`.active(
            #"{"ex":"https://example.com/x","px":{"@id":"https://example.com/p","@prefix":true}}"#
        )
        #expect(active.expand("ex:y", at: .vocabulary) == "ex:y")
        #expect(active.expand("px:y", at: .vocabulary) == "https://example.com/py")
    }

    @Test
    func `a null term decouples the name and a keyword-like name expands to nothing`() throws {
        let active = try `W3C.JSONLD.Context.Active Tests`.active(#"{"@vocab":"https://schema.org/","name":null}"#)
        #expect(active.expand("name", at: .vocabulary) == nil)
        #expect(active.expand("@foo", at: .vocabulary) == nil)
        #expect(active.expand("@id", at: .vocabulary) == "@id")
    }

    @Test
    func `remote contexts that load each other are refused`() {
        let loader = W3C.JSONLD.Context.Loader { iri in
            iri == "a" ? .iri("b") : .iri("a")
        }
        #expect(throws: W3C.JSONLD.Error.recursion("a")) {
            try W3C.JSONLD.Context.Active().applying(.iri("a"), loader: loader)
        }
    }

    @Test
    func `terms that define each other are refused`() {
        #expect(throws: W3C.JSONLD.Error.recursion("a")) {
            try `W3C.JSONLD.Context.Active Tests`.active(#"{"a":{"@id":"b","@type":"@id"},"b":{"@id":"a","@type":"@id"}}"#)
        }
    }
}

extension `W3C.JSONLD.Context.Active Tests`.Test.Unit {

    @Test
    func `a null context forgets the vocabulary, the language and the terms, and keeps the base`() throws {
        var active = W3C.JSONLD.Context.Active(base: "https://rule.law/")
        active.vocabulary = "https://schema.org/"
        active.language = try .init("nl")
        active.terms = ["a": .init("a", id: "https://a.example/")]
        #expect(try active.applying(.null) == W3C.JSONLD.Context.Active(base: "https://rule.law/"))
    }

    @Test
    func `a list of contexts applies each on top of those before it`() throws {
        let active = try `W3C.JSONLD.Context.Active Tests`.active(
            #"[{"@vocab":"https://one.example/","a":"https://a.example/"},{"@vocab":"https://two.example/"}]"#
        )
        #expect(active.vocabulary == "https://two.example/")
        #expect(active.expand("a", at: .vocabulary) == "https://a.example/")
    }

    @Test
    func `one remote context may be loaded twice, one after the other`() throws {
        let loader = W3C.JSONLD.Context.Loader { iri in iri == "a" ? .vocabulary("https://a.example/") : nil }
        let active = try W3C.JSONLD.Context.Active().applying(.list([.iri("a"), .iri("a")]), loader: loader)
        #expect(active.vocabulary == "https://a.example/")
    }

    @Test
    func `a base in a context resolves against the base before it`() throws {
        let active = try W3C.JSONLD.Context.Active(base: "https://rule.law/a/").applying(.definition(.init(base: "b/")))
        #expect(active.base == "https://rule.law/a/b/")
    }

    @Test
    func `a term may be defined by a term that comes after it`() throws {
        let active = try `W3C.JSONLD.Context.Active Tests`.active(
            #"{"a":"b","c":"d:x","b":"https://b.example/","d":"https://d.example/"}"#
        )
        #expect(active.expand("a", at: .vocabulary) == "https://b.example/")
        #expect(active.expand("c", at: .vocabulary) == "https://d.example/x")
    }

    @Test
    func `the type of a term is itself expanded`() throws {
        let active = try `W3C.JSONLD.Context.Active Tests`.active(
            #"{"x":"https://x.example/","a":{"@id":"x:a","@type":"x:T"},"b":{"@id":"x:b","@type":"@id"}}"#
        )
        #expect(active.terms["a"]?.type == "https://x.example/T")
        #expect(active.terms["b"]?.type == "@id")
    }

    @Test
    func `compaction to a vocabulary name gives way to a term with another meaning`() throws {
        let active = try `W3C.JSONLD.Context.Active Tests`.active(
            #"{"@vocab":"https://schema.org/","name":"https://other.example/name"}"#
        )
        #expect(active.compact("https://schema.org/name", at: .vocabulary) == "https://schema.org/name")
        #expect(active.compact("https://schema.org/", at: .vocabulary) == "https://schema.org/")
    }

    @Test
    func `compaction to a compact IRI gives way to a term with another meaning`() throws {
        let active = try `W3C.JSONLD.Context.Active Tests`.active(
            #"{"s":"https://schema.org/","s:name":{"@id":"https://other.example/name"}}"#
        )
        #expect(active.terms["s:name"]?.id == "https://other.example/name")
        #expect(active.compact("https://schema.org/name", at: .document) == "https://schema.org/name")
        #expect(active.compact("https://schema.org/author", at: .document) == "s:author")
        #expect(active.compact("https://schema.org/", at: .document) == "https://schema.org/")
    }

    @Test(arguments: [W3C.JSONLD.Context.Position.vocabulary, .document])
    func `compaction leaves a keyword as it is`(position: W3C.JSONLD.Context.Position) throws {
        let active = try `W3C.JSONLD.Context.Active Tests`.active(#"{"@vocab":"@","at":{"@id":"@t","@prefix":true}}"#)
        #expect(active.compact("@type", at: position) == "@type")
    }
}

extension `W3C.JSONLD.Context.Active Tests`.Test.`Edge Case` {

    @Test
    func `a term with a type is no prefix`() throws {
        let active = try `W3C.JSONLD.Context.Active Tests`.active(
            #"{"c":{"@id":"https://c.example/","@type":"@id"}}"#
        )
        #expect(active.expand("c:x", at: .vocabulary) == "c:x")
        #expect(active.compact("https://c.example/x", at: .vocabulary) == "https://c.example/x")
    }

    @Test(arguments: [":x", "1a:x", "a_b:x", "é:x", "aé:x"])
    func `text before a colon that is no scheme makes a name of the vocabulary`(name: String) throws {
        let active = try `W3C.JSONLD.Context.Active Tests`.active(#"{"@vocab":"https://schema.org/"}"#)
        #expect(active.expand(name, at: .vocabulary) == "https://schema.org/" + name)
    }

    @Test(arguments: ["urn:isbn:1", "a1+b-c.d:x", "A:x"])
    func `an absolute IRI is no name of the vocabulary`(iri: String) throws {
        let active = try `W3C.JSONLD.Context.Active Tests`.active(#"{"@vocab":"https://schema.org/"}"#)
        #expect(active.expand(iri, at: .vocabulary) == iri)
    }

    @Test
    func `a name stays as written where there is no vocabulary`() {
        #expect(W3C.JSONLD.Context.Active().expand("name", at: .vocabulary) == "name")
    }

    @Test
    func `a term whose own name stands before the colon of its IRI is defined once`() throws {
        let active = try `W3C.JSONLD.Context.Active Tests`.active(#"{"a":"a:x","b":"a:y"}"#)
        #expect(active.terms["a"]?.id == "a:x")
        #expect(active.terms["b"]?.id == "a:xy")
    }

    @Test
    func `a term may be used by several others`() throws {
        let active = try `W3C.JSONLD.Context.Active Tests`.active(
            #"{"a":"d:a","b":"d:b","c":"a","d":"https://d.example/"}"#
        )
        #expect(active.terms["a"]?.id == "https://d.example/a")
        #expect(active.terms["b"]?.id == "https://d.example/b")
        #expect(active.terms["c"]?.id == "https://d.example/a")
    }

    @Test
    func `a term defined by a name stands for that name where there is no vocabulary`() throws {
        let active = try `W3C.JSONLD.Context.Active Tests`.active(#"{"a":"b"}"#)
        #expect(active.expand("a", at: .vocabulary) == "b")
    }

    @Test
    func `compaction takes a shorter term before one that is first by name`() throws {
        let active = try `W3C.JSONLD.Context.Active Tests`.active(
            #"{"aa":"https://schema.org/name","z":"https://schema.org/name"}"#
        )
        #expect(active.compact("https://schema.org/name", at: .vocabulary) == "z")
    }

    @Test
    func `a value stays as written where the base is no IRI`() {
        #expect(W3C.JSONLD.Context.Active(base: "https://rule law/").expand("x", at: .document) == "x")
    }

    @Test
    func `only an at sign before letters looks like a keyword`() throws {
        let active = try `W3C.JSONLD.Context.Active Tests`.active(#"{"@vocab":"https://schema.org/"}"#)
        #expect(active.expand("@", at: .vocabulary) == "https://schema.org/@")
        #expect(active.expand("@a1", at: .vocabulary) == "https://schema.org/@a1")
        #expect(active.expand("@é", at: .vocabulary) == "https://schema.org/@é")
    }

    @Test
    func `a chain of 32 remote contexts is loaded and one of 33 is refused`() throws {
        let loader = W3C.JSONLD.Context.Loader { iri in
            iri.count == 32 ? .vocabulary("https://schema.org/") : .iri(iri + "a")
        }
        #expect(
            try W3C.JSONLD.Context.Active().applying(.iri("a"), loader: loader).vocabulary == "https://schema.org/"
        )
        let longer = W3C.JSONLD.Context.Loader { iri in .iri(iri + "a") }
        #expect(throws: W3C.JSONLD.Error.recursion(String(repeating: "a", count: 33))) {
            try W3C.JSONLD.Context.Active().applying(.iri("a"), loader: longer)
        }
    }
}
