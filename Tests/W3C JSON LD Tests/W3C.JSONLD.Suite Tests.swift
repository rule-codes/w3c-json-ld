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
        let refusal: String?
        let isOld: Bool
        let isNormative: Bool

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
                    expandContext: entry["option"]?["expandContext"]?.string,
                    refusal: entry["expectErrorCode"]?.string,
                    isOld: ["processingMode", "specVersion"].contains { entry["option"]?[$0]?.string == "json-ld-1.0" },
                    isNormative: entry["option"]?["normative"] != .bool(false)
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

    static func refusal(of iri: String) -> Reason? {
        guard iri.hasPrefix(published) else { return nil }
        do throws(any Swift.Error) {
            _ = try context(String(iri.dropFirst(published.count)))
            return nil
        } catch {
            return reason(error)
        }
    }

    static func reason(_ error: any Swift.Error) -> Reason? {
        switch error as? W3C.JSONLD.Error {
        case .unsupported(let keyword): .unread(keyword)
        case .keyword(let keyword): .refused(keyword)
        case .context(let iri): refusal(of: iri)
        default: nil
        }
    }

    static func holds(_ value: Value, where isWanted: (Value) -> Bool) -> Bool {
        if isWanted(value) { return true }
        return switch value {
        case .object(let object): object.contains { holds($0.value, where: isWanted) }
        case .array(let array): array.contains { holds($0, where: isWanted) }
        default: false
        }
    }

    static func isNested(_ value: Value) -> Bool {
        value["@list"]?.array?.contains { $0["@list"] != nil } ?? false
    }

    static func isNullJSON(_ value: Value) -> Bool {
        value["@type"]?.string == "@json" && value["@value"] == .null
    }

    static func withoutVersion(_ document: Value) -> Value {
        guard let object = document.object, let context = object["@context"]?.object else { return document }
        let kept = Value.object(IETF.RFC.`8259`.Object(context.filter { $0.key != "@version" }.map { ($0.key, $0.value) }))
        return .object(IETF.RFC.`8259`.Object(object.map { ($0.key, $0.key == "@context" ? kept : $0.value) }))
    }

    static func meaning(_ document: Value, _ test: Case) throws -> Value {
        let nodes = try W3C.JSONLD.Document(document).expanded(base: test.base, loader: loader).nodes
        return .array(IETF.RFC.`8259`.Array(nodes.map(expanded)))
    }

    static func reason(_ test: Case, actual: Value, expected: Value) throws -> Reason {
        if test.isOld { return .old }
        if !test.isNormative { return .nonNormative }
        if test.algorithm == "expand" {
            return holds(expected, where: isNested) ? .nested : holds(expected, where: isNullJSON) ? .null : .unexplained
        }
        if holds(try json(test.input), where: isNullJSON) { return .null }
        if same(actual, withoutVersion(expected)) { return .version }
        return same(try meaning(actual, test), try meaning(try json(test.input), test)) ? .form : .meaning
    }

    static func difference(_ test: Case) -> (reason: Reason, detail: String)? {
        do {
            let actual = try run(test)
            if test.negative {
                return (test.isOld ? .old : .accepted(test.refusal ?? ""), "accepted: \(actual)")
            }
            let expected = try json(try #require(test.expect))
            guard !same(actual, expected) else { return nil }
            return (try reason(test, actual: actual, expected: expected), "got \(actual) expected \(expected)")
        } catch {
            let reason = reason(error)
            if test.negative {
                guard case .unread = reason else { return nil }
            }
            return (reason ?? .unexplained, "\(error)")
        }
    }
}

extension `W3C.JSONLD.Suite Tests` {
    enum Reason: Hashable {
        case unread(String)
        case refused(String)
        case accepted(String)
        case nested
        case null
        case old
        case nonNormative
        case version
        case form
        case meaning
        case unexplained
    }

    static let expected: [Reason: Int] = [
        .unread("@container"): 109, .unread("@context"): 68, .unread("@protected"): 42, .unread("@reverse"): 36,
        .unread("@graph"): 26, .unread("@nest"): 22, .unread("@index"): 18, .unread("@json"): 18, .unread("@direction"): 16,
        .unread("@included"): 13, .unread("@import"): 7, .unread("@value"): 5, .unread("@type"): 4, .unread("@propagate"): 3,
        .unread("@set"): 2, .unread("@language"): 1,
        .refused("@language"): 8, .refused("@list"): 2, .refused("@vocab"): 1, .refused("@base"): 1, .refused("prop1"): 1,
        .accepted("invalid IRI mapping"): 4, .accepted("invalid term definition"): 4, .accepted("invalid type mapping"): 2,
        .accepted("colliding keywords"): 1, .accepted("cyclic IRI mapping"): 1, .accepted("invalid keyword alias"): 1,
        .accepted("IRI confused with prefix"): 1,
        .nested: 8, .null: 3, .old: 11, .nonNormative: 1, .version: 6, .form: 36, .meaning: 4,
    ]
}

extension `W3C.JSONLD.Suite Tests` {
    @Suite struct Test {
        @Suite struct Integration {}
    }
}

extension `W3C.JSONLD.Suite Tests`.Test.Integration {

    @Test
    func `every case of the two manifests gives what the standard expects, but for the reasons counted here`() {
        var differences: [`W3C.JSONLD.Suite Tests`.Reason: [String]] = [:]
        for test in `W3C.JSONLD.Suite Tests`.all {
            guard let difference = `W3C.JSONLD.Suite Tests`.difference(test) else { continue }
            differences[difference.reason, default: []].append(test.name)
        }
        #expect(`W3C.JSONLD.Suite Tests`.all.count == 636)
        #expect(differences.mapValues(\.count) == `W3C.JSONLD.Suite Tests`.expected, "\(differences)")
    }
}
