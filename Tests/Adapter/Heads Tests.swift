import Foundation
import SwiftCBOR
import Testing

@Suite
struct `Heads Tests` {

    /// A source of the caller's own, which counts what it is asked for.
    struct Source: CBORInputStream {
        var bytes: ArraySlice<UInt8>

        mutating func popByte() throws -> UInt8 {
            guard let byte = bytes.popFirst() else { throw CBORError.unfinishedSequence }
            return byte
        }

        mutating func popBytes(_ n: Int) throws -> ArraySlice<UInt8> {
            guard bytes.count >= n else { throw CBORError.unfinishedSequence }
            defer { bytes = bytes.dropFirst(n) }
            return bytes.prefix(n)
        }
    }

    @Test
    func `a first byte that starts no item gives nil`() throws {
        for byte: UInt8 in [0x1c, 0x1f, 0x3e, 0x3f, 0x5d, 0x7c, 0x9e, 0xbd, 0xdc, 0xdf, 0xfc, 0xfe] {
            #expect(try CBOR.decode([byte]) == nil)
        }
    }

    @Test
    func `a break outside an item and a badly written simple value are refused`() {
        #expect(throws: CBORError.wrongTypeInsideSequence) { try CBOR.decode([0xff]) }
        #expect(throws: CBORError.wrongTypeInsideSequence) { try CBOR.decode([0xf8, 0x1f]) }
    }

    @Test
    func `a length that no memory holds is refused`() {
        let count: [UInt8] = [0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff]
        for initial: UInt8 in [0x5b, 0x7b, 0x9b, 0xbb] {
            #expect(throws: CBORError.tooLongSequence) { try CBOR.decode([initial] + count) }
        }
        #expect(throws: DecodingError.self) { try CodableCBORDecoder().decode([Int].self, from: Data([0x9b] + count)) }
        #expect(throws: DecodingError.self) { try CodableCBORDecoder().decode([String: Int].self, from: Data([0xbb] + count)) }
    }

    @Test
    func `items are read from a source of the caller's own`() throws {
        let bytes: [UInt8] = [0x82, 0x19, 0x01, 0x00, 0x5f, 0x41, 0x01, 0x41, 0x02, 0xff, 0x20]
        let decoder = CBORDecoder(stream: Source(bytes: bytes[...]))
        #expect(try decoder.decodeItem() == .array([.unsignedInt(256), .byteString([1, 2])]))
        #expect(try decoder.decodeItem() == .negativeInt(0))
        #expect(throws: CBORError.unfinishedSequence) { try decoder.decodeItem() }
    }

    @Test
    func `every head is as wide as its type`() {
        #expect(CBOR.encodeUInt8(23) == [0x17])
        #expect(CBOR.encodeUInt8(24) == [0x18, 24])
        #expect(CBOR.encodeUInt16(1) == [0x19, 0, 1])
        #expect(CBOR.encodeUInt32(1) == [0x1a, 0, 0, 0, 1])
        #expect(CBOR.encodeUInt64(1) == [0x1b, 0, 0, 0, 0, 0, 0, 0, 1])
        #expect(CBOR.encodeNegativeInt(.min) == [0x3b, 0x7f, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff])
        let wide = CBOROptions(useShortestIntegerEncoding: false)
        #expect([UInt16(1)].encode(options: wide) == [0x81, 0x19, 0, 1])
        #expect([UInt32(1)].encode(options: wide) == [0x81, 0x1a, 0, 0, 0, 1])
    }

    @Test
    func `the bits of a NaN are kept, and a half float's NaN is quiet`() {
        #expect(CBOR.encodeHalf(Float(bitPattern: 0x7f80_2000)) == [0xf9, 0x7e, 0x01])
        #expect(Float(bitPattern: 0xffc0_0000).encode() == [0xf9, 0xfe, 0x00])
        #expect(Float(bitPattern: 0x7fc0_0001).encode() == [0xfa, 0x7f, 0xc0, 0x00, 0x01])
        #expect(Double(bitPattern: 0xfff8_0000_2000_0000).encode() == [0xfa, 0xff, 0xc0, 0x00, 0x01])
        #expect(Double(bitPattern: 0x7ff8_0000_0000_0001).encode() == [0xfb, 0x7f, 0xf8, 0, 0, 0, 0, 0, 1])
    }

    @Test
    func `an array as a byte string is in network order`() {
        #expect(CBOR.encode([UInt8(1), 2], asByteString: true) == [0x42, 1, 2])
        #expect(CBOR.encode([UInt16](), asByteString: true) == [0x40])
    }

    @Test
    func `an integer that does not fit the type asked for is refused`() {
        #expect(throws: DecodingError.self) { try CodableCBORDecoder().decode(Int8.self, from: Data([0x18, 0xc8])) }
        #expect(throws: DecodingError.self) { try CodableCBORDecoder().decode(Int.self, from: Data([0x3b] + Array(repeating: 0xff, count: 8))) }
    }
}
