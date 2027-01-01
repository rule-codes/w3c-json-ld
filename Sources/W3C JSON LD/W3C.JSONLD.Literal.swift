public import W3C

extension W3C.JSONLD {

    public struct Literal: Sendable, Hashable {

        public var scalar: Scalar

        public var type: String?

        public var language: IETF.RFC.`5646`.Tag?

        public var direction: Direction?

        public var index: String?

        public init(
            _ scalar: Scalar,
            type: String? = nil,
            language: IETF.RFC.`5646`.Tag? = nil,
            direction: Direction? = nil,
            index: String? = nil
        ) {
            self.scalar = scalar
            self.type = type
            self.language = language
            self.direction = direction
            self.index = index
        }
    }
}

extension W3C.JSONLD.Literal {

    public var isPlain: Bool {
        type == nil && language == nil && direction == nil && index == nil
    }

    public var string: String? {
        guard case .string(let value) = scalar else { return nil }
        return value
    }

    public var number: IETF.RFC.`8259`.Number? {
        guard case .number(let value) = scalar else { return nil }
        return value
    }

    public var bool: Bool? {
        guard case .bool(let value) = scalar else { return nil }
        return value
    }
}
