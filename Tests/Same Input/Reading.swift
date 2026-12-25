import Foundation
import SwiftCBOR

enum Reading {
    static func described(_ item: CBOR) -> String {
        switch item {
        case .unsignedInt(let value): "u\(value)"
        case .negativeInt(let value): "n\(value)"
        case .byteString(let value): "b\(value)"
        case .utf8String(let value): "s\(Array(value.utf8))"
        case .array(let items): "[\(items.map(described).joined(separator: ","))]"
        case .map(let map): "{\(map.map { "\(described($0.key)):\(described($0.value))" }.sorted().joined(separator: ","))}"
        case .tagged(let tag, let value): "t\(tag.rawValue)(\(described(value)))"
        case .simple(let value): "x\(value)"
        case .boolean(let value): "\(value)"
        case .null: "null"
        case .undefined: "undefined"
        case .half(let value): "h\(value.bitPattern)"
        case .float(let value): "f\(value.bitPattern)"
        case .double(let value): "d\(value.bitPattern)"
        case .break: "break"
        case .date(let value): "date\(value.timeIntervalSinceReferenceDate.bitPattern)"
        }
    }

    static func item(_ bytes: [UInt8], _ options: CBOROptions = CBOROptions()) throws -> String {
        try CBOR.decode(bytes, options: options).map(described) ?? "nothing"
    }

    static func items(_ input: Input) throws -> String {
        let decoder = CBORDecoder(input: input.bytes, options: input.options)
        var items: [String] = []
        do {
            while items.count < 100, let item = try decoder.decodeItem() {
                items.append(described(item))
            }
        } catch CBORError.unfinishedSequence {
            items.append("end")
        } catch {
            throw Refusal(given: items, error: error)
        }
        return items.joined(separator: " ")
    }

    static func limited(_ input: Input) throws -> String {
        try item(input.bytes, CBOROptions(dateStrategy: input.dates, maximumDepth: input.depth, rejectDuplicateMapKeys: input.rejects))
    }

    static func decoder(_ input: Input) -> CodableCBORDecoder {
        let decoder = CodableCBORDecoder()
        decoder.useStringKeys = input.strings
        decoder.dateStrategy = input.dates
        decoder.maximumDepth = input.depth
        return decoder
    }

    static func probed(_ input: Input) throws -> String {
        let decoder = decoder(input)
        decoder.userInfo[Probe.largest] = input.asks ? 0 : Heads.largest(input.bytes)
        return try decoder.decode(Probe.self, from: Data(input.bytes)).found
    }

    static func typed(_ input: Input) throws -> String {
        let data = Data(input.bytes)
        let decoder = decoder(input)
        return [
            Probe.tried { try decoder.decode(Record.self, from: data).described },
            Probe.tried { try decoder.decode(Int.self, from: data) },
            Probe.tried { try decoder.decode(String.self, from: data).debugDescription },
            Probe.tried { Array(try decoder.decode(Data.self, from: data)) },
            Probe.tried { try decoder.decode(Date.self, from: data).timeIntervalSinceReferenceDate.bitPattern },
            Probe.tried { try decoder.decode([Int].self, from: data) },
            Probe.tried { try decoder.decode([UInt8].self, from: data) },
            Probe.tried { try decoder.decode([[String]].self, from: data) },
            Probe.tried { try decoder.decode([String: Int].self, from: data).sorted { $0.key < $1.key }.map { "\($0.key):\($0.value)" } },
            Probe.tried { try decoder.decode(Record.Choice.self, from: data) },
            Probe.tried { try decoder.decode(Double?.self, from: data).map(\.bitPattern) },
        ].joined(separator: " | ")
    }
}
