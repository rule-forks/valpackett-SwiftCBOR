public import Foundation
import IETF_RFC_8949

public final class CodableCBORDecoder {
    public var useStringKeys: Bool = false
    public var dateStrategy: DateStrategy = .taggedAsEpochTimestamp
    public var maximumDepth: Int = .max

    struct _Options {
        let useStringKeys: Bool
        let dateStrategy: DateStrategy
        let maximumDepth: Int

        init(
            useStringKeys: Bool = false,
            dateStrategy: DateStrategy = .taggedAsEpochTimestamp,
            maximumDepth: Int = .max
        ) {
            self.useStringKeys = useStringKeys
            self.dateStrategy = dateStrategy
            self.maximumDepth = maximumDepth
        }

        func toCBOROptions() -> CBOROptions {
            return CBOROptions(
                useStringKeys: self.useStringKeys,
                dateStrategy: self.dateStrategy,
                maximumDepth: self.maximumDepth
            )
        }
    }

    var options: _Options {
        return _Options(useStringKeys: self.useStringKeys, dateStrategy: self.dateStrategy, maximumDepth: self.maximumDepth)
    }

    public init() {}

    public var userInfo: [CodingUserInfoKey: Any] = [:]

    public func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        return try decode(type, from: ArraySlice([UInt8](data)))
    }

    public func decode<T: Decodable>(_ type: T.Type, from data: ArraySlice<UInt8>) throws -> T {
        if type == Date.self {
            guard let cbor = try? CBORDecoder(input: data, options: self.options.toCBOROptions()).decodeItem(),
                case .date(let date) = cbor,
                let value = date as? T
            else {
                let context = DecodingError.Context(codingPath: [], debugDescription: "Unable to decode data for Date")
                throw DecodingError.dataCorrupted(context)
            }
            return value
        } else if type == Data.self {
            guard let cbor = try? CBORDecoder(input: data, options: self.options.toCBOROptions()).decodeItem(),
                case .byteString(let bytes) = cbor,
                let value = Data(bytes) as? T
            else {
                let context = DecodingError.Context(codingPath: [], debugDescription: "Unable to decode data for Data")
                throw DecodingError.dataCorrupted(context)
            }
            return value
        }
        return try T(from: _CBORDecoder(data: data, context: CodingContext(userInfo: self.userInfo, options: self.options)))
    }

    func setOptions(_ newOptions: _Options) {
        self.useStringKeys = newOptions.useStringKeys
        self.dateStrategy = newOptions.dateStrategy
        self.maximumDepth = newOptions.maximumDepth
    }
}

final class _CBORDecoder {
    let context: CodingContext<CodableCBORDecoder._Options>

    var codingPath: [any CodingKey] { context.codingPath }

    var userInfo: [CodingUserInfoKey: Any] { context.userInfo }

    var container: (any CBORDecodingContainer)?
    fileprivate var data: ArraySlice<UInt8>

    init(data: ArraySlice<UInt8>, context: CodingContext<CodableCBORDecoder._Options>) {
        self.data = data
        self.context = context
    }
}

extension _CBORDecoder: Decoder {
    func container<Key: CodingKey>(keyedBy type: Key.Type) throws -> KeyedDecodingContainer<Key> {
        try ensureDepth()

        try ensureMap(self.data.first, keyType: Key.self)

        let container = KeyedContainer<Key>(data: self.data, context: self.context)
        _ = try container.nestedContainers()
        self.container = container

        return KeyedDecodingContainer(container)
    }

    func decode<T: Decodable>(_ type: T.Type) throws -> T {
        if type == Data.self, let format = self.data.first, (0x40...0x5b).contains(format),
            let data = try self.makeUnkeyedContainer().decodeByteString() as? T
        {
            return data
        }
        return try T(from: self)
    }

    func unkeyedContainer() throws -> any UnkeyedDecodingContainer {
        return try self.makeUnkeyedContainer()
    }

    private func makeUnkeyedContainer() throws -> UnkeyedContainer {
        try ensureDepth()

        try ensureArray(self.data.first)

        let isByteString = (self.data.first ?? 0) >= 0x40 && (self.data.first ?? 0) <= 0x5f

        let container = UnkeyedContainer(data: self.data, context: self.context, isByteString: isByteString)
        self.container = container

        return container
    }

    func singleValueContainer() throws -> any SingleValueDecodingContainer {
        let container = SingleValueContainer(data: self.data, context: self.context)
        self.container = container

        return container
    }

    private func ensureDepth() throws(DecodingError) {
        guard context.currentDepth < context.options.maximumDepth else {
            let failure = DecodingError.Context(
                codingPath: self.codingPath,
                debugDescription: "Maximum decoding depth of \(context.options.maximumDepth) exceeded"
            )
            throw DecodingError.dataCorrupted(failure)
        }
    }

    func ensureMap<Key: CodingKey>(_ initialByte: UInt8?, keyType: Key.Type) throws {
        switch initialByte {
        case .some(0xa0...0xbf):
            return

        case nil:
            throw self.context.unexpectedEndOfData

        case .some(let byte):
            let typeDescriptionOfByte = typeDescriptionFromByte(byte) ?? "unknown"
            let context = DecodingError.Context(
                codingPath: self.codingPath,
                debugDescription: "Expected map but found \(typeDescriptionOfByte)"
            )
            throw DecodingError.typeMismatch(keyType, context)
        }
    }

    func ensureArray(_ initialByte: UInt8?) throws {
        switch initialByte {
        case .some(0x80...0x9f), .some(0x40...0x5f):
            return

        case nil:
            throw self.context.unexpectedEndOfData

        case .some(let byte):
            let typeDescriptionOfByte = typeDescriptionFromByte(byte) ?? "unknown"
            let context = DecodingError.Context(
                codingPath: self.codingPath,
                debugDescription: "Expected array but found \(typeDescriptionOfByte)"
            )
            throw DecodingError.typeMismatch(Array<Any?>.self, context)
        }
    }
}

protocol CBORDecodingContainer: AnyObject {
    var context: CodingContext<CodableCBORDecoder._Options> { get }

    var data: ArraySlice<UInt8> { get set }
    var index: Data.Index { get set }
}

extension CBORDecodingContainer {
    var codingPath: [any CodingKey] { context.codingPath }

    var userInfo: [CodingUserInfoKey: Any] { context.userInfo }

    var options: CodableCBORDecoder._Options { context.options }

    func readByte() throws -> UInt8 {
        guard self.index < self.data.endIndex else {
            throw self.context.unexpectedEndOfData
        }
        defer { self.index += 1 }
        return self.data[self.index]
    }

    func peekByte() throws -> UInt8 {
        guard self.index < self.data.endIndex else {
            throw self.context.unexpectedEndOfData
        }
        return self.data[self.index]
    }

    func peek(_ length: Int) throws -> ArraySlice<UInt8> {
        let nextIndex = self.index.advanced(by: length)
        guard nextIndex <= self.data.endIndex else {
            throw self.context.unexpectedEndOfData
        }

        return self.data[self.index..<(nextIndex)]
    }

    func readArgument(_ format: UInt8) throws -> UInt64 {
        let bytes = try self.peek(argumentSize(format))
        self.index += bytes.count
        switch try IETF.RFC.`8949`.Token(initial: format, argument: bytes) {
        case .bytes(.definite(let argument)), .array(.definite(let argument)), .map(.definite(let argument)):
            return argument.value

        default:
            throw DecodingError.dataCorrupted(
                DecodingError.Context(codingPath: self.codingPath, debugDescription: "Invalid format: \(format)")
            )
        }
    }
}

func typeDescriptionFromByte(_ byte: UInt8) -> String? {
    switch byte {
    case 0x00...0x1b, 0x20...0x3b: return "integer"
    case 0x40...0x5b, 0x5f: return "byte string"
    case 0x60...0x7b, 0x7f: return "string"
    case 0x80...0x9f: return "array"
    case 0xa0...0xbf: return "map"
    case 0xc0: return "text-based date/time"
    case 0xc1: return "epoch-based date/time"
    case 0xc2...0xdb: return "unspecified tagged value"
    case 0xf4, 0xf5: return "boolean"
    case 0xf6: return "null"
    case 0xf8...0xfb: return "float"

    default:
        return nil
    }
}
