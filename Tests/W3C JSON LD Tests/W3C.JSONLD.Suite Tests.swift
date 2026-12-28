import Foundation
import Testing
import W3C_JSON_LD

enum `W3C.JSONLD.Suite Tests` {}

extension `W3C.JSONLD.Suite Tests` {

    typealias Value = IETF.RFC.`8259`.Value

    struct Case: Sendable, CustomTestStringConvertible {
        let algorithm: String
        let id: String
        let negative: Bool
        let input: String
        let context: String?
        let expect: String?
        let base: String
        let expandContext: String?

        var name: String { "\(algorithm)\(id)" }
        var testDescription: String { name }
    }

    static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .appendingPathComponent("Fixtures/json-ld-api")

    static let published = "https://w3c.github.io/json-ld-api/tests/"

    static func bytes(_ path: String) throws -> [UInt8] {
        Array(try Data(contentsOf: root.appendingPathComponent(path)))
    }

    static func json(_ path: String) throws -> Value {
        try IETF.RFC.`8259`.Decode.parse(try bytes(path).map { Byte(bitPattern: $0) })
    }

    static func cases(_ algorithm: String) throws -> [Case] {
        let manifest = try json("\(algorithm)-manifest.jsonld")
        return try (manifest["sequence"]?.array).map { sequence in
            try sequence.map { entry in
                let input = try #require(entry["input"]?.string)
                return Case(
                    algorithm: algorithm,
                    id: try #require(entry["@id"]?.string),
                    negative: entry["@type"]?.array?.contains { $0.string == "jld:NegativeEvaluationTest" } ?? false,
                    input: input,
                    context: entry["context"]?.string,
                    expect: entry["expect"]?.string,
                    base: entry["option"]?["base"]?.string ?? published + input,
                    expandContext: entry["option"]?["expandContext"]?.string
                )
            }
        } ?? []
    }

    static let all: [Case] = {
        do {
            return try cases("expand") + cases("compact")
        } catch {
            return []
        }
    }()

    static let loader = W3C.JSONLD.Context.Loader { iri in
        guard iri.hasPrefix(published) else { return nil }
        do {
            guard let context = try json(String(iri.dropFirst(published.count)))["@context"] else { return nil }
            return try W3C.JSONLD.Context(context)
        } catch {
            return nil
        }
    }

    static func context(_ path: String) throws -> W3C.JSONLD.Context? {
        try json(path)["@context"].map(W3C.JSONLD.Context.init)
    }

    static func run(_ test: Case) throws -> Value {
        var document = try W3C.JSONLD.Document(parsing: try bytes(test.input))
        if test.algorithm == "compact" {
            let context = try context(try #require(test.context)) ?? .definition(.init())
            return try document.compacted(to: context, base: test.base, loader: loader).value
        }
        if let path = test.expandContext, let outer = try context(path) {
            document.context = if let inner = document.context { .list([outer, inner]) } else { outer }
        }
        return .array(IETF.RFC.`8259`.Array(try document.expanded(base: test.base, loader: loader).nodes.map(expanded)))
    }

    static func expanded(_ node: W3C.JSONLD.Node) -> Value {
        var members: [(key: String, value: Value)] = []
        if let id = node.id {
            members.append((key: "@id", value: .string(id)))
        }
        if !node.types.isEmpty {
            members.append((key: "@type", value: .array(IETF.RFC.`8259`.Array(node.types.map { .string($0) }))))
        }
        for property in node.properties {
            members.append((key: property.key, value: .array(IETF.RFC.`8259`.Array(property.values.map(expanded)))))
        }
        return .object(IETF.RFC.`8259`.Object(members))
    }

    static func expanded(_ value: W3C.JSONLD.Value) -> Value {
        switch value {
        case .node(let node):
            return expanded(node)

        case .list(let values):
            return .object(IETF.RFC.`8259`.Object([(key: "@list", value: .array(IETF.RFC.`8259`.Array(values.map(expanded))))]))

        case .literal(let literal):
            guard literal.isPlain else { return value.value }
            return .object(IETF.RFC.`8259`.Object([(key: "@value", value: value.value)]))
        }
    }

    static func same(_ lhs: Value, _ rhs: Value, ordered: Bool = false) -> Bool {
        switch (lhs, rhs) {
        case (.object(let left), .object(let right)):
            return left.count == right.count
                && left.allSatisfy { member in
                    right[member.key].map { same(member.value, $0, ordered: member.key == "@list") } ?? false
                }

        case (.array(let left), .array(let right)):
            guard left.count == right.count else { return false }
            if ordered { return zip(left, right).allSatisfy { same($0, $1) } }
            var unmatched = Swift.Array(right)
            return left.allSatisfy { element in
                guard let index = unmatched.firstIndex(where: { same(element, $0) }) else { return false }
                unmatched.remove(at: index)
                return true
            }

        case (.number(let left), .number(let right)):
            return left.double == right.double

        default:
            return lhs == rhs
        }
    }

    static func difference(_ test: Case) -> String? {
        do {
            let actual = try run(test)
            if test.negative { return "accepted: \(actual)" }
            let expected = try json(try #require(test.expect))
            return same(actual, expected) ? nil : "got \(actual) expected \(expected)"
        } catch let error as W3C.JSONLD.Error {
            if case .unsupported = error { return "\(error)" }
            return test.negative ? nil : "\(error)"
        } catch {
            return "\(error)"
        }
    }
}

extension `W3C.JSONLD.Suite Tests` {
    @Suite struct Test {
        @Suite struct Integration {}
    }
}

extension `W3C.JSONLD.Suite Tests` {

    static func differences() throws -> [String] {
        let groups = try #require(try json("differences.json").object)
        return groups.flatMap { group in group.value.array?.compactMap(\.string) ?? [] }
    }

    static let known: Set<String> = {
        do {
            return Set(try differences())
        } catch {
            return []
        }
    }()
}

extension `W3C.JSONLD.Suite Tests`.Test.Integration {

    @Test
    func `every case of the two manifests runs, and every listed difference names one`() throws {
        let names = `W3C.JSONLD.Suite Tests`.all.map(\.name)
        let differences = try `W3C.JSONLD.Suite Tests`.differences()
        #expect(names.count == 636)
        #expect(differences.count == 486)
        #expect(Set(differences).count == differences.count)
        #expect(Set(differences).isSubset(of: names))
    }

    @Test(arguments: `W3C.JSONLD.Suite Tests`.all)
    func `a case gives what the standard expects unless it is listed`(test: `W3C.JSONLD.Suite Tests`.Case) {
        let difference = `W3C.JSONLD.Suite Tests`.difference(test)
        #expect((difference != nil) == `W3C.JSONLD.Suite Tests`.known.contains(test.name), "\(difference ?? "passes, so take it off the list")")
    }
}
