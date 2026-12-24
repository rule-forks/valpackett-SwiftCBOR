import Foundation

extension _CBORDecoder {
    final class SingleValueContainer {
        let context: CodingContext<CodableCBORDecoder._Options>

        var data: ArraySlice<UInt8>
        var index: Data.Index

        init(data: ArraySlice<UInt8>, context: CodingContext<CodableCBORDecoder._Options>) {
            self.context = context
            self.data = data
            self.index = self.data.startIndex
        }

    }
}

extension _CBORDecoder.SingleValueContainer {
    private func item() -> CBOR? {
        try? CBORDecoder(input: self.data, options: self.options.toCBOROptions()).decodeItem()
    }

    private var invalidFormat: DecodingError.Context {
        DecodingError.Context(codingPath: self.codingPath, debugDescription: "Invalid format: \(self.data)")
    }

    private func value<T>(_ type: T.Type, _ read: (CBOR) -> T?) throws(DecodingError) -> T {
        guard let item = item() else { throw .dataCorrupted(invalidFormat) }
        guard let value = read(item) else { throw .typeMismatch(type, invalidFormat) }
        return value
    }

    private func integer<T: FixedWidthInteger>(_ type: T.Type) throws(DecodingError) -> T {
        try value(type) { item in
            switch item {
            case .unsignedInt(let argument): T(exactly: argument)
            case .negativeInt(let argument): T(exactly: ~Int128(argument))
            default: nil
            }
        }
    }
}

extension _CBORDecoder.SingleValueContainer: SingleValueDecodingContainer {
    func decodeNil() -> Bool { item() == .null }

    func decode(_ type: Bool.Type) throws -> Bool {
        try value(type) { item in
            guard case .boolean(let bool) = item else { return nil }
            return bool
        }
    }

    func decode(_ type: String.Type) throws -> String {
        try value(type) { item in
            guard case .utf8String(let string) = item else { return nil }
            return string
        }
    }

    func decode(_ type: Double.Type) throws -> Double {
        try value(type) { item in
            switch item {
            case .double(let number): number
            case .float(let number), .half(let number): Double(number)
            case .date(let date): date.timeIntervalSinceReferenceDate
            default: nil
            }
        }
    }

    func decode(_ type: Float.Type) throws -> Float {
        try value(type) { item in
            switch item {
            case .float(let number), .half(let number): number
            default: nil
            }
        }
    }

    func decode(_ type: Int.Type) throws -> Int { try integer(type) }

    func decode(_ type: Int8.Type) throws -> Int8 { try integer(type) }

    func decode(_ type: Int16.Type) throws -> Int16 { try integer(type) }

    func decode(_ type: Int32.Type) throws -> Int32 { try integer(type) }

    func decode(_ type: Int64.Type) throws -> Int64 { try integer(type) }

    func decode(_ type: UInt.Type) throws -> UInt { try integer(type) }

    func decode(_ type: UInt8.Type) throws -> UInt8 { try integer(type) }

    func decode(_ type: UInt16.Type) throws -> UInt16 { try integer(type) }

    func decode(_ type: UInt32.Type) throws -> UInt32 { try integer(type) }

    func decode(_ type: UInt64.Type) throws -> UInt64 { try integer(type) }

    func decode<T: Decodable>(_ type: T.Type) throws -> T {
        let decoder = _CBORDecoder(data: self.data, context: self.context.deeper())
        let value = try decoder.decode(type)
        if let nextIndex = decoder.container?.index {
            self.index = nextIndex
        }

        return value
    }
}

extension _CBORDecoder.SingleValueContainer: CBORDecodingContainer {}
