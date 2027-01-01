public import W3C

extension W3C.JSONLD.Context {

    public struct Term: Sendable, Hashable {

        public var name: String

        public var id: String?

        public var reverse: String?

        public var type: String?

        public var containers: Set<String>

        public var language: IETF.RFC.`5646`.Tag?

        public var direction: W3C.JSONLD.Literal.Direction?

        public var index: String?

        public var nest: String?

        public var context: W3C.JSONLD.Context?

        public var prefix: Bool?

        public var protected: Bool?

        public var nulls: Set<String>

        public var isExpanded: Bool

        var location: String?

        public init(
            _ name: String,
            id: String?,
            reverse: String? = nil,
            type: String? = nil,
            containers: Set<String> = [],
            language: IETF.RFC.`5646`.Tag? = nil,
            direction: W3C.JSONLD.Literal.Direction? = nil,
            index: String? = nil,
            nest: String? = nil,
            context: W3C.JSONLD.Context? = nil,
            prefix: Bool? = nil,
            protected: Bool? = nil,
            nulls: Set<String> = [],
            isExpanded: Bool = false
        ) {
            self.name = name
            self.id = id
            self.reverse = reverse
            self.type = type
            self.containers = containers
            self.language = language
            self.direction = direction
            self.index = index
            self.nest = nest
            self.context = context
            self.prefix = prefix
            self.protected = protected
            self.nulls = nulls
            self.isExpanded = isExpanded
            self.location = nil
        }
    }
}

extension W3C.JSONLD.Context.Term {

    public var isSimple: Bool {
        !isExpanded && id != nil && reverse == nil && type == nil && containers.isEmpty && language == nil
            && direction == nil && index == nil && nest == nil && context == nil && prefix == nil && protected == nil
            && nulls.isEmpty
    }

    public var isPrefix: Bool {
        prefix == true && id != nil
    }

    var isNull: Bool {
        if nulls.contains("@id") { return true }
        return !isExpanded && id == nil && reverse == nil && type == nil && containers.isEmpty && language == nil
    }

    static let delimiters: Set<Character> = [":", "/", "?", "#", "[", "]", "@"]
}
