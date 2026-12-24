import IETF_RFC_8949

extension IETF.RFC.`8949`.Length {
    init(_ count: Int) {
        self = .definite(IETF.RFC.`8949`.Argument(UInt64(count)))
    }
}

extension IETF.RFC.`8949`.Token {
    init(_ value: Int64) {
        self =
            value < 0
            ? .negative(IETF.RFC.`8949`.Argument(~UInt64(bitPattern: value)))
            : .unsigned(IETF.RFC.`8949`.Argument(UInt64(value)))
    }

    init<T: FixedWidthInteger & UnsignedInteger>(_ value: T, options: CBOROptions) {
        self =
            options.useShortestIntegerEncoding
            ? .unsigned(IETF.RFC.`8949`.Argument(UInt64(value)))
            : .unsigned(ofFullWidth: value)
    }

    static func unsigned<T: FixedWidthInteger & UnsignedInteger>(ofFullWidth value: T) -> Self {
        let width: IETF.RFC.`8949`.Width =
            switch T.bitWidth {
            case 8: .one
            case 16: .two
            case 32: .four
            default: .eight
            }
        let argument = UInt64(value)
        return .unsigned(IETF.RFC.`8949`.Argument(argument, width: width) ?? IETF.RFC.`8949`.Argument(argument))
    }

    var bytes: [UInt8] {
        withCBOROutput { IETF.RFC.`8949`.append(head: self, to: &$0) }
    }

    init?(initial: UInt8, argument: ArraySlice<UInt8>) throws(CBORError) {
        if initial == 0xff {
            self = .break
            return
        }
        var head: [UInt8] = []
        head.reserveCapacity(1 + argument.count)
        head.append(initial)
        head.append(contentsOf: argument)
        var reader = IETF.RFC.`8949`.Reader(head, depth: 1)
        do throws(IETF.RFC.`8949`.Error) {
            guard case .token(let token) = try reader.next() else { throw .truncated(at: head.count) }
            self = token
        } catch {
            switch error {
            case .truncated: throw .unfinishedSequence
            case .invalidSimple: throw .wrongTypeInsideSequence
            default: return nil
            }
        }
    }
}

extension CBOR.Tag {
    var head: IETF.RFC.`8949`.Token { .tag(IETF.RFC.`8949`.Argument(rawValue)) }
}

func argumentSize(_ initial: UInt8) -> Int {
    let information = initial & 0x1f
    return (24...27).contains(information) ? 1 << Int(information - 24) : 0
}
