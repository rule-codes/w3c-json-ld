import W3C

extension W3C.JSONLD {

    static func array(_ values: [IETF.RFC.`8259`.Value]) -> IETF.RFC.`8259`.Value {
        .array(IETF.RFC.`8259`.Array(values))
    }

    static func object(_ members: [(key: String, value: IETF.RFC.`8259`.Value)]) -> IETF.RFC.`8259`.Value {
        .object(IETF.RFC.`8259`.Object(members))
    }

    static func elements(_ value: IETF.RFC.`8259`.Value) -> [IETF.RFC.`8259`.Value] {
        switch value {
        case .array(let array):
            Swift.Array(array)

        default:
            [value]
        }
    }

    static func add(
        _ value: IETF.RFC.`8259`.Value,
        to object: inout IETF.RFC.`8259`.Object,
        at key: String,
        asArray: Bool = true
    ) {
        if asArray {
            if let existing = object[key] {
                if existing.array == nil { object[key] = array([existing]) }
            } else {
                object[key] = array([])
            }
        }
        if case .array(let values) = value {
            for value in values {
                add(value, to: &object, at: key, asArray: false)
            }
        } else if let existing = object[key] {
            object[key] = array(elements(existing) + [value])
        } else {
            object[key] = value
        }
    }

    static func isList(_ value: IETF.RFC.`8259`.Value) -> Bool {
        value["@list"] != nil
    }

    static func isGraph(_ value: IETF.RFC.`8259`.Value) -> Bool {
        guard let object = value.object, object["@graph"] != nil else { return false }
        return object.allSatisfy { ["@graph", "@id", "@index", "@context"].contains($0.key) }
    }

    static func isNode(_ value: IETF.RFC.`8259`.Value) -> Bool {
        value.object != nil && value["@value"] == nil && value["@list"] == nil && value["@set"] == nil
    }

    static func isBlank(_ value: String) -> Bool {
        value.hasPrefix("_:")
    }
}
