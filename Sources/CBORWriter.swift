import IETF_RFC_8949

#if canImport(Foundation)
    public import Foundation
#endif

func withCBOROutput(_ body: (inout [UInt8]) throws -> Void) rethrows -> [UInt8] {
    var output: [UInt8] = []
    try body(&output)
    return output
}

extension Int {
    public func encode(into output: inout [UInt8], options: CBOROptions = CBOROptions()) {
        IETF.RFC.`8949`.append(head: IETF.RFC.`8949`.Token(Int64(self)), to: &output)
    }
}

extension Int8 {
    public func encode(into output: inout [UInt8], options: CBOROptions = CBOROptions()) {
        IETF.RFC.`8949`.append(head: IETF.RFC.`8949`.Token(Int64(self)), to: &output)
    }
}

extension Int16 {
    public func encode(into output: inout [UInt8], options: CBOROptions = CBOROptions()) {
        IETF.RFC.`8949`.append(head: IETF.RFC.`8949`.Token(Int64(self)), to: &output)
    }
}

extension Int32 {
    public func encode(into output: inout [UInt8], options: CBOROptions = CBOROptions()) {
        IETF.RFC.`8949`.append(head: IETF.RFC.`8949`.Token(Int64(self)), to: &output)
    }
}

extension Int64 {
    public func encode(into output: inout [UInt8], options: CBOROptions = CBOROptions()) {
        IETF.RFC.`8949`.append(head: IETF.RFC.`8949`.Token(self), to: &output)
    }
}

extension UInt {
    public func encode(into output: inout [UInt8], options: CBOROptions = CBOROptions()) {
        IETF.RFC.`8949`.append(head: .unsigned(IETF.RFC.`8949`.Argument(UInt64(self))), to: &output)
    }
}

extension UInt8 {
    public func encode(into output: inout [UInt8], options: CBOROptions = CBOROptions()) {
        IETF.RFC.`8949`.append(head: .unsigned(IETF.RFC.`8949`.Argument(UInt64(self))), to: &output)
    }
}

extension UInt16 {
    public func encode(into output: inout [UInt8], options: CBOROptions = CBOROptions()) {
        IETF.RFC.`8949`.append(head: IETF.RFC.`8949`.Token(self, options: options), to: &output)
    }
}

extension UInt32 {
    public func encode(into output: inout [UInt8], options: CBOROptions = CBOROptions()) {
        IETF.RFC.`8949`.append(head: IETF.RFC.`8949`.Token(self, options: options), to: &output)
    }
}

extension UInt64 {
    public func encode(into output: inout [UInt8], options: CBOROptions = CBOROptions()) {
        IETF.RFC.`8949`.append(head: IETF.RFC.`8949`.Token(self, options: options), to: &output)
    }
}

extension String {
    public func encode(into output: inout [UInt8], options: CBOROptions = CBOROptions()) {
        IETF.RFC.`8949`.append(text: self, to: &output)
    }
}

extension Float {
    public func encode(into output: inout [UInt8], options: CBOROptions = CBOROptions()) {
        if options.useShortestFloatEncoding {
            output.append(contentsOf: CBOR.encodePreferredFloat(self))
        } else {
            IETF.RFC.`8949`.append(head: .single(self), to: &output)
        }
    }
}

extension Double {
    public func encode(into output: inout [UInt8], options: CBOROptions = CBOROptions()) {
        if options.useShortestFloatEncoding {
            output.append(contentsOf: CBOR.encodePreferredDouble(self))
        } else {
            IETF.RFC.`8949`.append(head: .double(self), to: &output)
        }
    }
}

extension Bool {
    public func encode(into output: inout [UInt8], options: CBOROptions = CBOROptions()) {
        IETF.RFC.`8949`.append(head: .simple(self ? 21 : 20), to: &output)
    }
}

extension Optional where Wrapped: CBOREncodable {
    public func encode(into output: inout [UInt8], options: CBOROptions = CBOROptions()) {
        switch self {
        case .some(let wrapped):
            wrapped.encode(into: &output, options: options)

        case .none:
            IETF.RFC.`8949`.append(head: .simple(22), to: &output)
        }
    }
}

extension Array where Element: CBOREncodable {
    public func encode(into output: inout [UInt8], options: CBOROptions = CBOROptions()) {
        IETF.RFC.`8949`.append(head: .array(IETF.RFC.`8949`.Length(self.count)), to: &output)
        for element in self {
            element.encode(into: &output, options: options)
        }
    }
}

extension Dictionary where Key: CBOREncodable, Value: CBOREncodable {
    public func encode(into output: inout [UInt8], options: CBOROptions = CBOROptions()) {
        appendCBORMap(self, into: &output, options: options)
    }
}

func appendCBORMap<Key: CBOREncodable, Value: CBOREncodable>(
    _ map: [Key: Value],
    into output: inout [UInt8],
    options: CBOROptions
) {
    if options.forbidNonStringMapKeys {
        requireStringKey(Key.self)
    }
    IETF.RFC.`8949`.append(head: .map(IETF.RFC.`8949`.Length(map.count)), to: &output)

    if options.shouldSortMapKeys {
        let sortedEntries = map.map {
            (encodedKey: $0.key.encode(options: options), value: $0.value)
        }.sorted(by: {
            $0.encodedKey.lexicographicallyPrecedes($1.encodedKey)
        })

        for entry in sortedEntries {
            output.append(contentsOf: entry.encodedKey)
            entry.value.encode(into: &output, options: options)
        }
    } else {
        for (key, value) in map {
            key.encode(into: &output, options: options)
            value.encode(into: &output, options: options)
        }
    }
}

extension CBOR {
    public func encode(into output: inout [UInt8], options: CBOROptions = CBOROptions()) {
        switch self {
        case .unsignedInt(let value):
            IETF.RFC.`8949`.append(head: .unsigned(IETF.RFC.`8949`.Argument(value)), to: &output)

        case .negativeInt(let value):
            IETF.RFC.`8949`.append(head: .negative(IETF.RFC.`8949`.Argument(value)), to: &output)

        case .byteString(let value):
            IETF.RFC.`8949`.append(bytes: value, to: &output)

        case .utf8String(let value):
            value.encode(into: &output, options: options)

        case .array(let value):
            value.encode(into: &output, options: options)

        case .map(let value):
            appendCBORMap(value, into: &output, options: options)

        case .tagged(let tag, let value):
            IETF.RFC.`8949`.append(head: tag.head, to: &output)
            value.encode(into: &output, options: options)

        case .simple(let value):
            precondition(value < 24 || value >= 32, "CBOR simple values 24...31 are reserved")
            IETF.RFC.`8949`.append(head: .simple(value), to: &output)

        case .boolean(let value):
            value.encode(into: &output, options: options)

        case .null:
            IETF.RFC.`8949`.append(head: .simple(22), to: &output)

        case .undefined:
            IETF.RFC.`8949`.append(head: .simple(23), to: &output)

        case .half(let value):
            output.append(contentsOf: CBOR.encodeHalf(value))

        case .float(let value):
            value.encode(into: &output, options: options)

        case .double(let value):
            value.encode(into: &output, options: options)

        case .break:
            IETF.RFC.`8949`.append(head: .break, to: &output)

        #if canImport(Foundation)
            case .date(let value):
                output.append(contentsOf: CBOR.encodeDate(value, options: options))
        #endif
        }
    }
}

extension NSNull {
    public func encode(into output: inout [UInt8], options: CBOROptions = CBOROptions()) {
        IETF.RFC.`8949`.append(head: .simple(22), to: &output)
    }
}

#if canImport(Foundation)
    extension Date {
        public func encode(into output: inout [UInt8], options: CBOROptions = CBOROptions()) {
            output.append(contentsOf: CBOR.encodeDate(self, options: options))
        }
    }

    extension Data {
        public func encode(into output: inout [UInt8], options: CBOROptions = CBOROptions()) {
            IETF.RFC.`8949`.append(bytes: self, to: &output)
        }
    }
#endif
