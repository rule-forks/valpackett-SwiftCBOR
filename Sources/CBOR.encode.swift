import IEEE_754
import IETF_RFC_8949

#if canImport(Foundation)
    public import Foundation
#endif

let isBigEndian = Int(bigEndian: 42) == 42

extension CBOR {
    public static func encode<T: CBOREncodable>(_ value: T, options: CBOROptions = CBOROptions()) -> [UInt8] {
        withCBOROutput { value.encode(into: &$0, options: options) }
    }

    public static func encode<T: CBOREncodable>(_ array: [T], asByteString: Bool = false, options: CBOROptions = CBOROptions()) -> [UInt8] {
        guard asByteString else { return encodeArray(array, options: options) }
        var res = IETF.RFC.`8949`.Token.bytes(IETF.RFC.`8949`.Length(array.count)).bytes
        let size = array.count * MemoryLayout<T>.size
        let content = array.withUnsafeBytes { unsafe Array($0.prefix(size)) }
        if isBigEndian || T.self == UInt8.self {
            res.append(contentsOf: content)
        } else {
            res.append(contentsOf: content.reversed())
        }
        return res
    }

    public static func encode<A: CBOREncodable, B: CBOREncodable>(_ dict: [A: B], options: CBOROptions = CBOROptions()) -> [UInt8] {
        return encodeMap(dict, options: options)
    }

    public static func encodeUInt8(_ x: UInt8) -> [UInt8] {
        return x.encode()
    }

    public static func encodeUInt16(_ x: UInt16) -> [UInt8] {
        return IETF.RFC.`8949`.Token.unsigned(ofFullWidth: x).bytes
    }

    public static func encodeUInt32(_ x: UInt32) -> [UInt8] {
        return IETF.RFC.`8949`.Token.unsigned(ofFullWidth: x).bytes
    }

    public static func encodeUInt64(_ x: UInt64) -> [UInt8] {
        return IETF.RFC.`8949`.Token.unsigned(ofFullWidth: x).bytes
    }

    public static func encodeNegativeInt(_ x: Int64) -> [UInt8] {
        assert(x < 0)
        return IETF.RFC.`8949`.Token(x).bytes
    }

    public static func encodeByteString(_ bs: [UInt8], options: CBOROptions = CBOROptions()) -> [UInt8] {
        return withCBOROutput { IETF.RFC.`8949`.append(bytes: bs, to: &$0) }
    }

    #if canImport(Foundation)
        public static func encodeData(_ data: Data, options: CBOROptions = CBOROptions()) -> [UInt8] {
            return withCBOROutput { IETF.RFC.`8949`.append(bytes: data, to: &$0) }
        }
    #endif

    public static func encodeString(_ str: String, options: CBOROptions = CBOROptions()) -> [UInt8] {
        return withCBOROutput { IETF.RFC.`8949`.append(text: str, to: &$0) }
    }

    public static func encodeArray<T: CBOREncodable>(_ arr: [T], options: CBOROptions = CBOROptions()) -> [UInt8] {
        withCBOROutput { arr.encode(into: &$0, options: options) }
    }

    internal static func encodeCBORMap(_ map: [CBOR: CBOR], options: CBOROptions = CBOROptions()) -> [UInt8] {
        withCBOROutput { appendCBORMap(map, into: &$0, options: options) }
    }

    public static func encodeMap<A: CBOREncodable, B: CBOREncodable>(_ map: [A: B], options: CBOROptions = CBOROptions()) -> [UInt8] {
        withCBOROutput { map.encode(into: &$0, options: options) }
    }

    public static func encodeMap<A: CBOREncodable>(_ map: [A: Any?], options: CBOROptions = CBOROptions()) throws -> [UInt8] {
        if options.forbidNonStringMapKeys {
            try ensureStringKey(A.self)
        }
        var res = IETF.RFC.`8949`.Token.map(IETF.RFC.`8949`.Length(map.count)).bytes
        try CBOR.encodeMap(map, into: &res, options: options)
        return res
    }

    public static func encodeTagged<T: CBOREncodable>(tag: Tag, value: T, options: CBOROptions = CBOROptions()) -> [UInt8] {
        var res = tag.head.bytes
        res.append(contentsOf: value.encode(options: options))
        return res
    }

    public static func encodeSimpleValue(_ x: UInt8) -> [UInt8] {
        precondition(x < 24 || x >= 32, "CBOR simple values 24...31 are reserved")
        return IETF.RFC.`8949`.Token.simple(x).bytes
    }

    public static func encodeNull() -> [UInt8] {
        return IETF.RFC.`8949`.Token.simple(22).bytes
    }

    public static func encodeUndefined() -> [UInt8] {
        return IETF.RFC.`8949`.Token.simple(23).bytes
    }

    public static func encodeBreak() -> [UInt8] {
        return IETF.RFC.`8949`.Token.break.bytes
    }

    public static func encodeHalf(_ x: Float) -> [UInt8] {
        let quiet: UInt16 = x.isNaN ? 0x0200 : 0
        let half = IETF.RFC.`8949`.Half(bitPattern: IEEE.`754`.Binary16.bitPattern(rounding: x) | quiet)
        return IETF.RFC.`8949`.Token.half(half).bytes
    }

    public static func encodeFloat(_ x: Float) -> [UInt8] {
        return IETF.RFC.`8949`.Token.single(x).bytes
    }

    public static func encodeDouble(_ x: Double) -> [UInt8] {
        return IETF.RFC.`8949`.Token.double(x).bytes
    }

    static func encodePreferredFloat(_ x: Float) -> [UInt8] {
        guard let half = IEEE.`754`.Binary16.bitPattern(exactly: x) else { return encodeFloat(x) }
        return IETF.RFC.`8949`.Token.half(IETF.RFC.`8949`.Half(bitPattern: half)).bytes
    }

    static func encodePreferredDouble(_ x: Double) -> [UInt8] {
        if let half = IEEE.`754`.Binary16.bitPattern(exactly: x) {
            return IETF.RFC.`8949`.Token.half(IETF.RFC.`8949`.Half(bitPattern: half)).bytes
        }
        if x.isNaN {
            let bits = x.bitPattern
            guard bits & 0x1FFF_FFFF == 0 else { return encodeDouble(x) }
            let significand = UInt32((bits & 0x000F_FFFF_FFFF_FFFF) >> 29)
            return encodeFloat(Float(bitPattern: UInt32((bits >> 32) & 0x8000_0000) | 0x7F80_0000 | significand))
        }
        let float = Float(x)
        return Double(float).bitPattern == x.bitPattern ? encodeFloat(float) : encodeDouble(x)
    }

    public static func encodeBool(_ x: Bool) -> [UInt8] {
        return IETF.RFC.`8949`.Token.simple(x ? 21 : 20).bytes
    }

    public static func encodeArrayStreamStart() -> [UInt8] {
        return IETF.RFC.`8949`.Token.array(.indefinite).bytes
    }

    public static func encodeMapStreamStart() -> [UInt8] {
        return IETF.RFC.`8949`.Token.map(.indefinite).bytes
    }

    public static func encodeStringStreamStart() -> [UInt8] {
        return IETF.RFC.`8949`.Token.text(.indefinite).bytes
    }

    public static func encodeByteStringStreamStart() -> [UInt8] {
        return IETF.RFC.`8949`.Token.bytes(.indefinite).bytes
    }

    public static func encodeStreamEnd() -> [UInt8] {
        return IETF.RFC.`8949`.Token.break.bytes
    }

    public static func encodeArrayChunk<T: CBOREncodable>(_ chunk: [T], options: CBOROptions = CBOROptions()) -> [UInt8] {
        var res: [UInt8] = []
        res.reserveCapacity(chunk.count * MemoryLayout<T>.size)
        res.append(contentsOf: chunk.flatMap { return $0.encode(options: options) })
        return res
    }

    public static func encodeMapChunk<A: CBOREncodable, B: CBOREncodable>(_ map: [A: B], options: CBOROptions = CBOROptions()) -> [UInt8] {
        if options.forbidNonStringMapKeys {
            requireStringKey(A.self)
        }
        var res: [UInt8] = []
        let count = map.count
        res.reserveCapacity(count * MemoryLayout<A>.size + count * MemoryLayout<B>.size)
        for (k, v) in map {
            res.append(contentsOf: k.encode(options: options))
            res.append(contentsOf: v.encode(options: options))
        }
        return res
    }

    #if canImport(Foundation)
        public static func encodeDate(_ date: Date, options: CBOROptions = CBOROptions()) -> [UInt8] {
            let timeInterval = date.timeIntervalSince1970
            let (integral, fractional) = modf(timeInterval)

            let seconds = Int64(integral)
            let nanoseconds = Int32(fractional * Double(NSEC_PER_SEC))

            switch options.dateStrategy {
            case .annotatedMap:
                var dateCBOR: CBOR
                if seconds < 0 && nanoseconds == 0 {
                    dateCBOR = CBOR.negativeInt(UInt64(-Double(timeInterval + 1)))
                } else if seconds > UInt32.max {
                    dateCBOR = CBOR.double(timeInterval)
                } else if nanoseconds != 0 {
                    dateCBOR = CBOR.double(timeInterval)
                } else {
                    dateCBOR = CBOR.unsignedInt(UInt64(seconds))
                }

                let map: [String: CBOR] = [
                    AnnotatedMapDateStrategy.typeKey: .utf8String(AnnotatedMapDateStrategy.typeValue),
                    AnnotatedMapDateStrategy.valueKey: dateCBOR,
                ]
                return map.encode(options: options)

            case .taggedAsEpochTimestamp:
                var res = CBOR.Tag.epochBasedDateTime.head.bytes
                if seconds < 0 && nanoseconds == 0 {
                    res.append(contentsOf: CBOR.encodeNegativeInt(Int64(timeInterval)))
                } else if seconds > UInt32.max {
                    res.append(contentsOf: CBOR.encodeDouble(timeInterval))
                } else if nanoseconds != 0 {
                    res.append(contentsOf: CBOR.encodeDouble(timeInterval))
                } else {
                    res.append(contentsOf: CBOR.encode(Int(seconds), options: options))
                }

                return res
            }
        }
    #endif

    public static func encodeAny(_ any: Any?, options: CBOROptions = CBOROptions()) throws -> [UInt8] {
        switch any {
        case let value as Int:
            return value.encode()

        case let value as Int8:
            return value.encode()

        case let value as Int16:
            return value.encode()

        case let value as Int32:
            return value.encode()

        case let value as Int64:
            return value.encode()

        case let value as UInt:
            return value.encode()

        case let value as UInt8:
            return value.encode()

        case let value as UInt16:
            return value.encode()

        case let value as UInt32:
            return value.encode()

        case let value as UInt64:
            return value.encode()

        case let value as String:
            return value.encode(options: options)

        case let value as Float:
            return value.encode()

        case let value as Double:
            return value.encode()

        case let value as Bool:
            return value.encode()

        #if canImport(Foundation)
            case let value as Data:
                return CBOR.encodeData(value, options: options)

            case let value as Date:
                return CBOR.encodeDate(value, options: options)

            case is NSNull:
                return CBOR.encodeNull()
        #endif

        case let anyArr as [Any?]:
            var res = IETF.RFC.`8949`.Token.array(IETF.RFC.`8949`.Length(anyArr.count)).bytes
            let encodedInners = try anyArr.reduce(into: []) { acc, next in
                acc.append(contentsOf: try encodeAny(next, options: options))
            }
            res.append(contentsOf: encodedInners)
            return res

        case let anyMap as [String: Any?]:
            var res = IETF.RFC.`8949`.Token.map(IETF.RFC.`8949`.Length(anyMap.count)).bytes
            try CBOR.encodeMap(anyMap, into: &res, options: options)
            return res

        case is Void:
            return CBOR.encodeUndefined()

        case nil:
            return CBOR.encodeNull()

        default:
            if let encodable = any as? any CBOREncodable {
                return CBOR.encode(encodable, options: options)
            } else if let encodable = any as? any Codable {
                let encoder = CodableCBOREncoder()
                encoder.setOptions(options.toCodableEncoderOptions())
                return try [UInt8](encoder.encode(encodable))
            }
            throw CBOREncoderError.invalidType
        }
    }

    internal static func cborFromAny(_ any: Any?, options: CBOROptions = CBOROptions()) throws -> CBOR {
        switch any {
        case let value as Int:
            return cborFromInt64(Int64(value))

        case let value as Int8:
            return cborFromInt64(Int64(value))

        case let value as Int16:
            return cborFromInt64(Int64(value))

        case let value as Int32:
            return cborFromInt64(Int64(value))

        case let value as Int64:
            return cborFromInt64(value)

        case let value as UInt:
            return CBOR.unsignedInt(UInt64(value))

        case let value as UInt8:
            return CBOR.unsignedInt(UInt64(value))

        case let value as UInt16:
            return CBOR.unsignedInt(UInt64(value))

        case let value as UInt32:
            return CBOR.unsignedInt(UInt64(value))

        case let value as UInt64:
            return CBOR.unsignedInt(value)

        case let value as String:
            return CBOR.utf8String(value)

        case let value as Float:
            return CBOR.float(value)

        case let value as Double:
            return CBOR.double(value)

        case let value as Bool:
            return CBOR.boolean(value)

        #if canImport(Foundation)
            case let value as Data:
                return CBOR.byteString([UInt8](value))

            case let value as Date:
                return CBOR.date(value)

            case is NSNull:
                return CBOR.null
        #endif

        case let anyArr as [Any?]:
            return try CBOR.array(anyArr.map { try cborFromAny($0) })

        case let anyMap as [String: Any?]:
            return try CBOR.map(
                Dictionary(
                    uniqueKeysWithValues: anyMap.map { try (cborFromAny($0.key), cborFromAny($0.value)) }
                )
            )

        case is Void:
            return CBOR.undefined

        case nil:
            return CBOR.null

        default:
            if let encodable = any as? any CBOREncodable {
                return encodable.toCBOR(options: options)
            } else if let encodable = any as? any Codable {
                let encoder = CodableCBOREncoder()
                encoder.setOptions(options.toCodableEncoderOptions())
                let encoded = try [UInt8](encoder.encode(encodable))
                guard let decoded = try CBOR.decode(encoded) else {
                    throw CBOREncoderError.invalidType
                }
                return decoded
            }
            throw CBOREncoderError.invalidType
        }
    }

    private static func cborFromInt64(_ i: Int64) -> CBOR {
        i.toCBOR()
    }

    private static func encodeMap<A: CBOREncodable>(_ map: [A: Any?], into res: inout [UInt8], options: CBOROptions = CBOROptions()) throws {
        if options.forbidNonStringMapKeys {
            try ensureStringKey(A.self)
        }
        if options.shouldSortMapKeys {
            let sortedKeysWithEncodedKeys = map.map {
                (encoded: $0.key.encode(options: options), value: $0.value)
            }.sorted(by: {
                $0.encoded.lexicographicallyPrecedes($1.encoded)
            })

            try sortedKeysWithEncodedKeys.forEach { keyTuple in
                res.append(contentsOf: keyTuple.encoded)
                let encodedVal = try encodeAny(keyTuple.value, options: options)
                res.append(contentsOf: encodedVal)
            }
        } else {
            for (k, v) in map {
                res.append(contentsOf: k.encode(options: options))
                let encodedVal = try encodeAny(v, options: options)
                res.append(contentsOf: encodedVal)
            }
        }
    }
}
