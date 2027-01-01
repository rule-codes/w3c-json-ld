import IETF_RFC_3986
import W3C

extension W3C.JSONLD {

    static func resolve(_ value: String, against base: String?) -> String {
        guard !isAbsolute(value), !isKeyword(value), !isBlank(value), let base else { return value }
        do throws(IETF.RFC.`3986`.Error) {
            return try IETF.RFC.`3986`.URI(base).resolve(value).value
        } catch {
            return value
        }
    }

    static func relative(_ iri: String, to base: String) -> String {
        let target = parts(iri)
        let source = parts(base)
        guard !target.root.isEmpty, target.root == source.root else { return iri }
        if target.segments == source.segments {
            if target.query == source.query {
                if !target.fragment.isEmpty { return String(target.fragment) }
            } else if !target.query.isEmpty {
                return String(target.query + target.fragment)
            }
        }
        var targetSegments = target.segments
        var sourceSegments = source.segments
        if !sourceSegments.isEmpty { sourceSegments.removeLast() }
        while let first = sourceSegments.first, targetSegments.count > 1, targetSegments.first == first {
            sourceSegments.removeFirst()
            targetSegments.removeFirst()
        }
        var result = String(repeating: "../", count: sourceSegments.count)
        result += targetSegments.joined(separator: "/")
        result += String(target.query + target.fragment)
        if result.isEmpty { return "./" }
        if looksLikeKeyword(result) { return "./" + result }
        return result
    }

    private struct Parts {

        var root: Substring

        var segments: [Substring]

        var query: Substring

        var fragment: Substring
    }

    private static func parts(_ iri: String) -> Parts {
        var rest = Substring(iri)
        var fragment: Substring = ""
        var query: Substring = ""
        if let hash = rest.firstIndex(of: "#") {
            fragment = rest[hash...]
            rest = rest[..<hash]
        }
        if let mark = rest.firstIndex(of: "?") {
            query = rest[mark...]
            rest = rest[..<mark]
        }
        var root: Substring = ""
        if let colon = rest.firstIndex(of: ":") {
            var end = rest.index(after: colon)
            if rest[end...].hasPrefix("//") {
                end = rest.index(end, offsetBy: 2)
                end = rest[end...].firstIndex(of: "/") ?? rest.endIndex
            }
            root = rest[..<end]
            rest = rest[end...]
        }
        return Parts(
            root: root,
            segments: rest.split(separator: "/", omittingEmptySubsequences: false),
            query: query,
            fragment: fragment
        )
    }
}
