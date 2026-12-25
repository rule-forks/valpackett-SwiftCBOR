import Foundation

struct Probe: Decodable {
    struct Key: CodingKey {
        let stringValue: String
        let intValue: Int?
        init(stringValue: String) { (self.stringValue, intValue) = (stringValue, nil) }
        init(intValue: Int) { (stringValue, self.intValue) = (String(intValue), intValue) }
    }

    static let largest = CodingUserInfoKey(rawValue: "largest")!

    let found: String

    init(from decoder: any Decoder) throws {
        do {
            let container = try decoder.container(keyedBy: Key.self)
            let keys = container.allKeys.sorted { ($0.stringValue, $0.intValue ?? .min) < ($1.stringValue, $1.intValue ?? .min) }
            var entries: [String] = []
            for key in keys {
                let value = try container.decode(Probe.self, forKey: key).found
                let null = Probe.tried { try container.decodeNil(forKey: key) }
                entries.append("\(key.stringValue.debugDescription)/\(key.intValue.map(String.init) ?? "-"): \(value) \(null) \(container.contains(key))")
            }
            found = "{\(entries.joined(separator: ", "))} " + Probe.tried { try container.decode(Bool.self, forKey: Key(stringValue: "flag")) }
            return
        } catch let DecodingError.typeMismatch(_, context) where context.debugDescription.hasPrefix("Expected map") {
        }
        do {
            var container = try decoder.unkeyedContainer()
            var values: [String] = []
            while !container.isAtEnd, values.count < 500 {
                values.append(try container.decode(Probe.self).found)
            }
            found = "[\(values.joined(separator: ", "))] \(container.count ?? -1)"
            return
        } catch let DecodingError.typeMismatch(_, context) where context.debugDescription.hasPrefix("Expected array") {
        }
        let single = try decoder.singleValueContainer()
        let largest = decoder.userInfo[Probe.largest] as? UInt64 ?? 0
        func integer<T: FixedWidthInteger & Decodable>(_ type: T.Type) -> String {
            largest <= UInt64(T.max) ? Probe.tried { try single.decode(T.self) } : "-"
        }
        found = [
            "\(single.decodeNil())",
            Probe.tried { try single.decode(Bool.self) },
            integer(Int.self),
            integer(Int8.self),
            integer(UInt16.self),
            integer(UInt64.self),
            Probe.tried { try single.decode(Float.self).bitPattern },
            Probe.tried { try single.decode(Double.self).bitPattern },
            Probe.tried { try single.decode(String.self).debugDescription },
            Probe.tried { try single.decode(Data.self).base64EncodedString() },
            Probe.tried { try single.decode(Date.self).timeIntervalSinceReferenceDate.bitPattern },
        ].joined(separator: " ")
    }

    static func tried<T>(_ read: () throws -> T) -> String {
        do {
            return "\(try read())"
        } catch {
            return Probe.named(error)
        }
    }

    static func named(_ error: any Error) -> String {
        switch error {
        case DecodingError.typeMismatch(let type, let context): "typeMismatch(\(type), \(context.debugDescription), \(context.codingPath.map(\.stringValue)))"
        case DecodingError.valueNotFound(let type, let context): "valueNotFound(\(type), \(context.debugDescription))"
        case DecodingError.keyNotFound(let key, let context): "keyNotFound(\(key.stringValue), \(context.codingPath.map(\.stringValue)))"
        case DecodingError.dataCorrupted(let context): "dataCorrupted(\(context.debugDescription), \(context.codingPath.map(\.stringValue)))"
        default: "\(error)"
        }
    }
}
