import IEEE_754
import IETF_RFC_8949

#if canImport(Foundation)
    import Foundation
#endif

public enum CBORError: Swift.Error {
    case unfinishedSequence
    case wrongTypeInsideSequence
    case tooLongSequence
    case incorrectUTF8String
    case maximumDepthExceeded
    case duplicateMapKey
}

extension CBOR {
    public static func decode(_ input: [UInt8], options: CBOROptions = CBOROptions()) throws -> CBOR? {
        return try CBORDecoder(input: input, options: options).decodeItem()
    }
}

public class CBORDecoder {
    private var istream: any CBORInputStream
    public var options: CBOROptions
    private var currentDepth = 0

    public init(stream: any CBORInputStream, options: CBOROptions = CBOROptions()) {
        self.istream = stream
        self.options = options
    }

    public init(input: ArraySlice<UInt8>, options: CBOROptions = CBOROptions()) {
        self.istream = ArraySliceUInt8(slice: input)
        self.options = options
    }

    public init(input: [UInt8], options: CBOROptions = CBOROptions()) {
        self.istream = ArraySliceUInt8(slice: ArraySlice(input))
        self.options = options
    }
}

func getDateFromTimestamp(_ item: CBOR) throws -> Date {
    switch item {
    case .double(let d):
        return Date(timeIntervalSince1970: TimeInterval(d))

    case .negativeInt(let n):
        return Date(timeIntervalSince1970: TimeInterval(-1 - Double(n)))

    case .half(let h):
        return Date(timeIntervalSince1970: TimeInterval(h))

    case .float(let f):
        return Date(timeIntervalSince1970: TimeInterval(f))

    case .unsignedInt(let u):
        return Date(timeIntervalSince1970: TimeInterval(u))

    default:
        throw CBORError.wrongTypeInsideSequence
    }
}

extension CBORDecoder {

    private func readHead(_ b: UInt8) throws -> IETF.RFC.`8949`.Token? {
        try IETF.RFC.`8949`.Token(initial: b, argument: try self.istream.popBytes(argumentSize(b)))
    }

    private func readLength(_ argument: IETF.RFC.`8949`.Argument) throws(CBORError) -> Int {
        guard let length = Int(exactly: argument.value) else {
            throw CBORError.tooLongSequence
        }
        return length
    }

    func readStringLength(_ b: UInt8) throws -> Int {
        switch try readHead(b) {
        case .bytes(.definite(let length)), .text(.definite(let length)): return try readLength(length)
        default: throw CBORError.wrongTypeInsideSequence
        }
    }

    private func readN(_ n: Int) throws -> [CBOR] {
        var result: [CBOR] = []
        result.reserveCapacity(min(n, 1024))
        for _ in 0..<n {
            guard let item = try decodeItem() else { throw CBORError.unfinishedSequence }
            result.append(item)
        }
        return result
    }

    func readUntilBreak(allowIndefiniteStrings: Bool = true) throws -> [CBOR] {
        var result: [CBOR] = []
        var cur = try decodeItem(allowIndefiniteStrings: allowIndefiniteStrings, allowBreak: true)
        while cur != CBOR.break {
            guard let curr = cur else { throw CBORError.unfinishedSequence }
            result.append(curr)
            cur = try decodeItem(allowIndefiniteStrings: allowIndefiniteStrings, allowBreak: true)
        }
        return result
    }

    private func readNPairs(_ n: Int) throws -> [CBOR: CBOR] {
        var result: [CBOR: CBOR] = [:]
        for _ in (0..<n) {
            guard let key = try decodeItem() else { throw CBORError.unfinishedSequence }
            guard let val = try decodeItem() else { throw CBORError.unfinishedSequence }
            if result[key] != nil, self.options.rejectDuplicateMapKeys {
                throw CBORError.duplicateMapKey
            }
            result[key] = val
        }
        return result
    }

    func readPairsUntilBreak() throws -> [CBOR: CBOR] {
        var result: [CBOR: CBOR] = [:]
        var key = try decodeItem(allowBreak: true)
        if key == CBOR.break {
            return result
        }
        var val = try decodeItem()
        while key != CBOR.break {
            guard let okey = key else { throw CBORError.unfinishedSequence }
            guard let oval = val else { throw CBORError.unfinishedSequence }
            if result[okey] != nil, self.options.rejectDuplicateMapKeys {
                throw CBORError.duplicateMapKey
            }
            result[okey] = oval
            do { key = try decodeItem(allowBreak: true) } catch CBORError.unfinishedSequence { key = nil }
            guard key != CBOR.break else { break }
            do { val = try decodeItem() } catch CBORError.unfinishedSequence { val = nil }
        }
        return result
    }

    public func decodeItem() throws -> CBOR? {
        return try decodeItem(allowIndefiniteStrings: true, allowBreak: false)
    }

    private func decodeItem(allowIndefiniteStrings: Bool = true, allowBreak: Bool = false) throws -> CBOR? {
        guard currentDepth <= options.maximumDepth
        else { throw CBORError.maximumDepthExceeded }

        currentDepth += 1
        defer { currentDepth -= 1 }
        let b = try istream.popByte()

        switch try readHead(b) {
        case .unsigned(let value): return CBOR.unsignedInt(value.value)
        case .negative(let value): return CBOR.negativeInt(value.value)

        case .bytes(.definite(let length)):
            return CBOR.byteString(Array(try istream.popBytes(try readLength(length))))

        case .bytes(.indefinite):
            guard allowIndefiniteStrings else { throw CBORError.wrongTypeInsideSequence }
            return CBOR.byteString(
                try readUntilBreak(allowIndefiniteStrings: false).flatMap { x -> [UInt8] in
                    guard case .byteString(let r) = x else { throw CBORError.wrongTypeInsideSequence }
                    return r
                }
            )

        case .text(.definite(let length)):
            return CBOR.utf8String(try Util.decodeUtf8(try istream.popBytes(try readLength(length))))

        case .text(.indefinite):
            guard allowIndefiniteStrings else { throw CBORError.wrongTypeInsideSequence }
            return CBOR.utf8String(
                try readUntilBreak(allowIndefiniteStrings: false).map { x -> String in
                    guard case .utf8String(let r) = x else { throw CBORError.wrongTypeInsideSequence }
                    return r
                }.joined()
            )

        case .array(.definite(let count)): return CBOR.array(try readN(try readLength(count)))
        case .array(.indefinite): return CBOR.array(try readUntilBreak())

        case .map(.definite(let count)):
            let pairs = try readNPairs(try readLength(count))
            if self.options.dateStrategy == .annotatedMap {
                if let annotatedType = pairs[CBOR.utf8String(AnnotatedMapDateStrategy.typeKey)],
                    annotatedType == CBOR.utf8String(AnnotatedMapDateStrategy.typeValue),
                    let dateEpochTimestampCBOR = pairs[CBOR.utf8String(AnnotatedMapDateStrategy.valueKey)],
                    let date = try? getDateFromTimestamp(dateEpochTimestampCBOR)
                {
                    return CBOR.date(date)
                }
            }
            return CBOR.map(pairs)

        case .map(.indefinite): return CBOR.map(try readPairsUntilBreak())

        case .tag(let tag):
            guard let item = try decodeItem() else { throw CBORError.unfinishedSequence }
            #if canImport(Foundation)
                if tag.value == 1 {
                    let date = try getDateFromTimestamp(item)
                    return CBOR.date(date)
                }
            #endif
            return CBOR.tagged(CBOR.Tag(rawValue: tag.value), item)

        case .simple(20): return CBOR.boolean(false)
        case .simple(21): return CBOR.boolean(true)
        case .simple(22): return CBOR.null
        case .simple(23): return CBOR.undefined
        case .simple(let value): return CBOR.simple(value)

        case .half(let half):
            let value = IEEE.`754`.Binary16.float(bitPattern: half.bitPattern)
            return CBOR.half(value.isNaN ? Float32.nan : value)

        case .single(let value): return CBOR.float(value)
        case .double(let value): return CBOR.double(value)

        case .break:
            guard allowBreak else { throw CBORError.wrongTypeInsideSequence }
            return CBOR.break

        case nil: return nil
        }
    }
}
