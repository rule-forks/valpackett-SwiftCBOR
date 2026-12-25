import Foundation
import SwiftCBOR

enum Writing {
    static func encoder(_ input: Input) -> CodableCBOREncoder {
        let encoder = CodableCBOREncoder()
        encoder.useStringKeys = input.strings
        encoder.dateStrategy = input.dates
        encoder.forbidNonStringMapKeys = input.forbids
        encoder.shouldSortMapKeys = input.sorts
        encoder.useShortestFloatEncoding = input.floats
        encoder.useShortestIntegerEncoding = input.integers
        return encoder
    }

    static func shown(_ bytes: [UInt8], ordered: Bool) throws -> String {
        ordered ? "\(bytes)" : "\(bytes.count) \(try Reading.item(bytes))"
    }

    static func ambiguous(_ item: CBOR, _ options: CBOROptions) -> Bool {
        switch item {
        case .array(let items): items.contains { ambiguous($0, options) }
        case .tagged(_, let value): ambiguous(value, options)
        case .map(let map):
            Set(map.keys.map { $0.encode(options: options) }).count < map.count
                || map.contains { ambiguous($0.key, options) || ambiguous($0.value, options) }
        default: false
        }
    }

    static func again(_ input: Input) throws -> String {
        guard let item = try CBOR.decode(input.bytes, options: input.options) else { return "nothing" }
        let options = CBOROptions(
            useStringKeys: input.strings,
            dateStrategy: input.dates,
            shouldSortMapKeys: input.sorts,
            useShortestFloatEncoding: input.floats,
            useShortestIntegerEncoding: input.integers
        )
        let written = item.encode(options: options)
        let ordered = input.sorts && !ambiguous(item, options)
        let read = Probe.tried { try Reading.item(written, input.options) }
        return "\(try shown(written, ordered: ordered)) \(ordered ? read : "")"
    }

    static func record(_ input: Input) throws -> String {
        let written = [UInt8](try encoder(input).encode(input.record))
        let back = Probe.tried { try Reading.decoder(input).decode(Record.self, from: Data(written)).described }
        return "\(try shown(written, ordered: input.sorts)) \(back)"
    }

    static func parts(_ input: Input) throws -> String {
        let record = input.record
        let options = input.options
        var written: [[UInt8]] = [
            CBOR.encode(record.flag, options: options),
            record.small.encode(options: options),
            record.number.encode(options: options),
            record.wide.encode(options: options),
            UInt32(truncatingIfNeeded: record.wide).encode(options: options),
            UInt16(truncatingIfNeeded: record.wide).encode(options: options),
            record.single.encode(options: options),
            record.double.encode(options: options),
            record.text.encode(options: options),
            record.data.encode(options: options),
            record.maybe.encode(options: options),
            record.list.encode(options: options),
            CBOR.encode(record.list, asByteString: true, options: options),
            CBOR.encode(record.bytes, asByteString: true, options: options),
            CBOR.encodeHalf(record.single),
            CBOR.encodeFloat(record.single),
            CBOR.encodeDouble(record.double),
            CBOR.encodeUInt16(UInt16(truncatingIfNeeded: record.wide)),
            CBOR.encodeUInt32(UInt32(truncatingIfNeeded: record.wide)),
            CBOR.encodeUInt64(record.wide),
            CBOR.encodeByteString(record.bytes),
            CBOR.encodeString(record.text),
            CBOR.encodeTagged(tag: CBOR.Tag(rawValue: record.wide), value: record.text, options: options),
            CBOR.encodeArrayStreamStart(),
            CBOR.encodeArrayChunk(record.list, options: options),
            CBOR.encodeMapStreamStart(),
            CBOR.encodeStringStreamStart(),
            CBOR.encodeByteStringStreamStart(),
            CBOR.encodeStreamEnd(),
        ]
        if record.date.timeIntervalSince1970.magnitude < 1e18 {
            written.append(CBOR.encodeDate(record.date, options: options))
            written.append(try CBOR.encodeAny(record.date, options: options))
        }
        let any: [Any?] = [record.number, record.wide, record.flag, record.single, record.double, record.text, record.data, nil, (), record.list, ["b": record.small, "a": record.maybe, "cc": nil] as [String: Any?]]
        written.append(try CBOR.encodeAny(any, options: CBOROptions(useShortestFloatEncoding: input.floats)))
        let map: [String: Any?] = ["b": record.number, "a": record.text, "aa": record.choice]
        let mapped = try CBOR.encodeMap(map, options: options)
        let ordered = input.sorts ? "\(mapped)" : "\(mapped.count)"
        written.append(CBOR.encodeMap(record.numbered, options: CBOROptions()))
        let converted = [record.number.toCBOR(options: options), record.text.toCBOR(options: options), record.data.toCBOR(options: options), record.single.toCBOR(options: options), record.maybe.toCBOR(options: options), record.list.toCBOR(options: options)]
        return "\(written) \(ordered) \(converted.map(Reading.described))"
    }
}
