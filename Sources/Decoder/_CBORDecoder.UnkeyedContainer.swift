import Foundation

extension _CBORDecoder {
    final class UnkeyedContainer {
        let context: CodingContext<CodableCBORDecoder._Options>

        var nestedContext: CodingContext<CodableCBORDecoder._Options> {
            self.context.nested(at: AnyCodingKey(intValue: self.isReadingUntilBreak ? self.currentIndex : (self.count ?? 0)))
        }

        var data: ArraySlice<UInt8>
        var index: Data.Index

        let isByteString: Bool

        lazy var count: Int? = {
            do {
                let format = try readByte()
                switch format {
                case 0x80...0x9b:
                    return Int(clamping: try readArgument(format))

                case 0x9f:
                    let containers = try readContainersUntilBreak()
                    _nestedContainers = containers
                    return containers.count

                case 0x40...0x5b:
                    return Int(exactly: try readArgument(format))

                default:
                    return nil
                }
            } catch {
                return nil
            }
        }()

        var currentIndex: Int = 0

        private var _nestedContainers: [any CBORDecodingContainer]?
        private var isReadingUntilBreak = false

        func decodeByteString() throws -> Data {
            guard let count = self.count, count <= self.data.endIndex - self.index else {
                throw self.context.unexpectedEndOfData
            }
            let start = self.index
            self.index += count
            self.currentIndex = count
            return Data(self.data[start..<self.index])
        }

        func nestedContainers() throws -> [any CBORDecodingContainer] {
            if let cached = self._nestedContainers {
                return cached
            }

            guard let count = self.count else {
                self._nestedContainers = []
                return []
            }

            if let cached = self._nestedContainers {
                return cached
            }

            var containers: [any CBORDecodingContainer] = []

            if self.isByteString {

                for _ in 0..<count {
                    let byte = try self.readByte()

                    let cborBytes: [UInt8]
                    if byte < 24 {
                        cborBytes = [byte]
                    } else {
                        cborBytes = [0x18, byte]
                    }

                    let container = _CBORDecoder.SingleValueContainer(
                        data: cborBytes[...],
                        context: self.nestedContext
                    )
                    containers.append(container)
                }
            } else {
                for _ in 0..<count {
                    let container = try self.decodeContainer()
                    containers.append(container)
                }
            }
            self.currentIndex = 0
            self._nestedContainers = containers
            return containers
        }

        func nestedContainer(at index: Int) throws -> any CBORDecodingContainer {
            let containers = try self.nestedContainers()
            guard index < containers.count else {
                throw DecodingError.dataCorruptedError(in: self, debugDescription: "Unexpected end of data")
            }
            return containers[index]
        }

        func readContainersUntilBreak() throws -> [any CBORDecodingContainer] {
            self.isReadingUntilBreak = true
            defer { self.isReadingUntilBreak = false }

            var containers: [any CBORDecodingContainer] = []
            while true {
                guard self.index < self.data.endIndex else {
                    throw DecodingError.dataCorruptedError(in: self, debugDescription: "Unexpected end of data")
                }
                if self.data[self.index] == 0xff {
                    break
                }
                containers.append(try self.decodeContainer())
            }
            self.currentIndex = 0
            return containers
        }

        init(data: ArraySlice<UInt8>, context: CodingContext<CodableCBORDecoder._Options>, isByteString: Bool = false) {
            self.context = context
            self.data = data
            self.index = self.data.startIndex
            self.isByteString = isByteString
        }

        var isAtEnd: Bool {
            guard let count = self.count else {
                return true
            }

            return currentIndex >= count
        }

        var isEmpty: Bool {
            if let count = self.count, count == 0 {
                return true
            }
            return false
        }

        func checkCanDecodeValue() throws {
            if self.isReadingUntilBreak {
                return
            }
            guard !self.isAtEnd else {
                throw DecodingError.dataCorruptedError(in: self, debugDescription: "Unexpected end of data")
            }
        }

    }
}

extension _CBORDecoder.UnkeyedContainer: UnkeyedDecodingContainer {

    func decodeNil() throws -> Bool {
        if self.isEmpty {
            return false
        }
        try checkCanDecodeValue()
        defer { self.currentIndex += 1 }

        switch try self.nestedContainer(at: self.currentIndex) {
        case let singleValueContainer as _CBORDecoder.SingleValueContainer:
            return singleValueContainer.decodeNil()

        case is _CBORDecoder.UnkeyedContainer, is _CBORDecoder.KeyedContainer<AnyCodingKey>:
            return false

        default:
            let context = DecodingError.Context(codingPath: self.codingPath, debugDescription: "cannot decode nil for index: \(self.currentIndex)")
            throw DecodingError.typeMismatch(Any?.self, context)
        }
    }

    func decode<T: Decodable>(_ type: T.Type) throws -> T {
        try checkCanDecodeValue()
        defer { self.currentIndex += 1 }

        let container = try self.nestedContainer(at: self.currentIndex)
        let context = self.context.deeper().nested(at: AnyCodingKey(intValue: self.currentIndex))
        return try _CBORDecoder(data: container.data, context: context).decode(type)
    }

    func nestedUnkeyedContainer() throws -> any UnkeyedDecodingContainer {
        try checkCanDecodeValue()
        defer { self.currentIndex += 1 }

        guard let container = try self.nestedContainer(at: self.currentIndex) as? _CBORDecoder.UnkeyedContainer else {
            throw DecodingError.typeMismatch(
                (any UnkeyedDecodingContainer).self,
                DecodingError.Context(codingPath: self.codingPath, debugDescription: "Cannot decode a nested unkeyed container at index \(self.currentIndex)")
            )
        }

        return container
    }

    func nestedContainer<NestedKey: CodingKey>(keyedBy type: NestedKey.Type) throws -> KeyedDecodingContainer<NestedKey> {
        try checkCanDecodeValue()
        defer { self.currentIndex += 1 }

        guard let anyCodingKeyContainer = try self.nestedContainer(at: self.currentIndex) as? _CBORDecoder.KeyedContainer<AnyCodingKey> else {
            throw DecodingError.typeMismatch(
                KeyedDecodingContainer<AnyCodingKey>.self,
                DecodingError.Context(codingPath: self.codingPath, debugDescription: "Cannot decode a nested keyed container at index \(self.currentIndex)")
            )
        }

        let container = _CBORDecoder.KeyedContainer<NestedKey>(
            data: anyCodingKeyContainer.data,
            context: anyCodingKeyContainer.context
        )
        return KeyedDecodingContainer(container)
    }

    func superDecoder() throws -> any Decoder {
        return _CBORDecoder(data: self.data, context: CodingContext(options: self.options, currentDepth: self.context.currentDepth + 1))
    }
}

extension _CBORDecoder.UnkeyedContainer {
    func decodeContainer() throws -> any CBORDecodingContainer {
        try checkCanDecodeValue()
        defer { self.currentIndex += 1 }

        let startIndex = self.index

        let length: Int
        let format = try self.readByte()

        switch format {
        case 0x00...0x1b, 0x20...0x3b:
            length = try getLengthOfItem(format: format, startIndex: startIndex)

        case 0x40...0x5b:
            length = try getLengthOfItem(format: format, startIndex: startIndex)

        case 0x5f:
            throw DecodingError.dataCorruptedError(in: self, debugDescription: "Handling byte strings with break bytes is not supported yet")

        case 0x60...0x7b:
            length = try getLengthOfItem(format: format, startIndex: startIndex)

        case 0x7f:
            throw DecodingError.dataCorruptedError(in: self, debugDescription: "Handling UTF8 strings with break bytes is not supported yet")

        case 0x80...0x9f:
            let container = _CBORDecoder.UnkeyedContainer(
                data: self.data.suffix(from: startIndex),
                context: self.nestedContext
            )
            _ = try container.nestedContainers()

            self.index = container.index
            if format == 0x9f {
                if self.data.suffix(from: self.index).count > 0 {
                    self.index = self.index.advanced(by: 1)
                }
            }
            return container

        case 0xa0...0xbf:
            let container = _CBORDecoder.KeyedContainer<AnyCodingKey>(
                data: self.data.suffix(from: startIndex),
                context: self.nestedContext
            )
            let _ = try container.nestedContainers()

            self.index = container.index
            if format == 0xbf {
                if self.data.suffix(from: self.index).count > 0 {
                    self.index = self.index.advanced(by: 1)
                }
            }
            return container

        case 0xc0:
            throw DecodingError.dataCorruptedError(in: self, debugDescription: "Handling text-based date/time is not supported yet")

        case 0xc1:
            length = try getLengthOfItem(format: try self.peekByte(), startIndex: startIndex.advanced(by: 1)) + 1

        case 0xc2...0xdb:
            throw DecodingError.dataCorruptedError(in: self, debugDescription: "Handling tags (other than epoch-based date/time) is not supported yet")

        case 0xe0...0xfb, 0xff:
            length = try getLengthOfItem(format: format, startIndex: startIndex.advanced(by: 1))

        default:
            throw DecodingError.dataCorruptedError(in: self, debugDescription: "Invalid format: \(format)")
        }

        let range: Range<Data.Index> = startIndex..<self.index.advanced(by: length)

        guard range.startIndex >= self.data.startIndex && range.endIndex <= self.data.endIndex else {
            throw DecodingError.dataCorruptedError(
                in: self,
                debugDescription: "Data range \(range) is out of bounds for data with range \(self.data.startIndex)..<\(self.data.endIndex)"
            )
        }

        self.index = range.upperBound

        return _CBORDecoder.SingleValueContainer(
            data: self.data[range.startIndex..<(range.endIndex)],
            context: self.context
        )
    }

    func getLengthOfItem(format: UInt8, startIndex: Data.Index) throws -> Int {
        switch format {
        case 0x00...0x1b, 0x20...0x3b:
            return argumentSize(format)

        case 0x40...0x5b, 0x60...0x7b:
            let decoder = CBORDecoder(input: self.data.suffix(from: startIndex.advanced(by: 1)))
            return try decoder.readStringLength(format) + argumentSize(format)

        case 0xe0...0xf3:
            return 0

        case 0xf4, 0xf5, 0xf6, 0xf7, 0xf8:
            return 0

        case 0xf9...0xfb:
            return argumentSize(format)

        case 0xff:
            return 0

        default:
            throw DecodingError.dataCorruptedError(in: self, debugDescription: "Invalid format for getting length of item: \(format)")
        }

    }
}

extension _CBORDecoder.UnkeyedContainer: CBORDecodingContainer {}
