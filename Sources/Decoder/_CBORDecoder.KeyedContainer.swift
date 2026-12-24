import Foundation

extension _CBORDecoder {
    final class KeyedContainer<Key: CodingKey> {

        var _nestedContainers: [AnyCodingKey: any CBORDecodingContainer]? = nil

        var _count: Int?

        var data: ArraySlice<UInt8>
        var index: Data.Index
        let context: CodingContext<CodableCBORDecoder._Options>

        init(data: ArraySlice<UInt8>, context: CodingContext<CodableCBORDecoder._Options>) {
            self.context = context
            self.data = data
            self.index = self.data.startIndex
        }

        func checkCanDecodeValue(forKey key: Key) throws {
            guard try self.nestedContainers().keys.contains(anyCodingKeyForKey(key)) else {
                let context = DecodingError.Context(codingPath: self.codingPath, debugDescription: "key not found: \(key)")
                throw DecodingError.keyNotFound(key, context)
            }
        }

        func nestedContainers() throws -> [AnyCodingKey: any CBORDecodingContainer] {
            if let nestedContainers = self._nestedContainers {
                return nestedContainers
            }

            guard let count = try count() else {
                return [:]
            }

            if let nestedContainers = self._nestedContainers {
                return nestedContainers
            }

            let unkeyedContainer = UnkeyedContainer(
                data: self.data.suffix(from: self.index),
                context: self.context
            )
            unkeyedContainer.count = count * 2

            let nestedContainers = try self.keyedContainers(of: unkeyedContainer, untilBreak: false)

            self.index = unkeyedContainer.index
            self._nestedContainers = nestedContainers
            return nestedContainers
        }

        private func keyedContainers(of items: UnkeyedContainer, untilBreak: Bool) throws -> [AnyCodingKey: any CBORDecodingContainer] {
            let containers = try untilBreak ? items.readContainersUntilBreak() : items.nestedContainers()
            guard containers.count.isMultiple(of: 2) else {
                throw DecodingError.dataCorrupted(
                    DecodingError.Context(
                        codingPath: self.codingPath,
                        debugDescription: "Malformed map data: expected a key and a value for each entry"
                    )
                )
            }

            var nestedContainers: [AnyCodingKey: any CBORDecodingContainer] = [:]
            var iterator = containers.makeIterator()

            for _ in 0..<containers.count / 2 {
                guard let keyContainer = iterator.next() as? _CBORDecoder.SingleValueContainer,
                    let container = iterator.next()
                else {
                    throw DecodingError.dataCorrupted(
                        DecodingError.Context(
                            codingPath: self.codingPath,
                            debugDescription: "Malformed map data: expected a key and a value for each entry"
                        )
                    )
                }

                let keyVal: AnyCodingKey
                if self.options.useStringKeys {
                    let stringKey = try keyContainer.decode(String.self)
                    keyVal = AnyCodingKey(stringValue: stringKey)
                } else {
                    keyVal = try keyContainer.decode(AnyCodingKey.self)
                }
                nestedContainers[keyVal] = container
            }
            return nestedContainers
        }

        func count() throws -> Int? {
            if let count = self._count {
                return count
            }

            let count: Int?

            let format = try self.readByte()
            switch format {
            case 0xa0...0xbb: count = Int(min(try self.readArgument(format), UInt64(Int.max / 2)))

            case 0xbf:
                let unkeyedContainer = UnkeyedContainer(
                    data: self.data.suffix(from: self.index),
                    context: self.context
                )
                let nestedContainers = try self.keyedContainers(of: unkeyedContainer, untilBreak: true)
                self.index = unkeyedContainer.index
                self._nestedContainers = nestedContainers
                count = nestedContainers.count

            default:
                let context = DecodingError.Context(
                    codingPath: self.codingPath,
                    debugDescription: "Unable to get count of elements in dictionary"
                )
                throw DecodingError.typeMismatch(Int.self, context)
            }

            self._count = count
            return count
        }
    }
}

extension _CBORDecoder.KeyedContainer: KeyedDecodingContainerProtocol {
    var allKeys: [Key] {
        if let containers = try? self.nestedContainers() {
            return containers.keys.map { $0.key() }
        }
        return []
    }

    func contains(_ key: Key) -> Bool {
        if let containers = try? self.nestedContainers() {
            return containers.keys.contains(anyCodingKeyForKey(key))
        }
        return false
    }

    func decodeNil(forKey key: Key) throws -> Bool {
        let container = try self.nestedContainers()[anyCodingKeyForKey(key)]
        switch container {
        case let container as _CBORDecoder.SingleValueContainer:
            return container.decodeNil()

        case let container as _CBORDecoder.UnkeyedContainer:
            return try container.decodeNil()

        case let container as _CBORDecoder.KeyedContainer<AnyCodingKey>:
            return try container.decodeNil(forKey: anyCodingKeyForKey(key))

        case nil:
            return false

        default:
            let context = DecodingError.Context(codingPath: self.codingPath, debugDescription: "cannot decode nil for key: \(key)")
            throw DecodingError.typeMismatch(Any?.self, context)
        }
    }

    func decode<T: Decodable>(_ type: T.Type, forKey key: Key) throws -> T {
        try checkCanDecodeValue(forKey: key)

        guard let container = try self.nestedContainers()[anyCodingKeyForKey(key)] else {
            let context = DecodingError.Context(codingPath: self.codingPath, debugDescription: "key not found: \(key)")
            throw DecodingError.keyNotFound(key, context)
        }
        return try _CBORDecoder(data: container.data, context: self.context.deeper().nested(at: key)).decode(type)
    }

    func nestedUnkeyedContainer(forKey key: Key) throws -> any UnkeyedDecodingContainer {
        try checkCanDecodeValue(forKey: key)

        guard let unkeyedContainer = try self.nestedContainers()[anyCodingKeyForKey(key)] as? _CBORDecoder.UnkeyedContainer else {
            throw DecodingError.dataCorruptedError(forKey: key, in: self, debugDescription: "cannot decode nested container for key: \(key)")
        }

        return unkeyedContainer
    }

    func nestedContainer<NestedKey: CodingKey>(keyedBy type: NestedKey.Type, forKey key: Key) throws -> KeyedDecodingContainer<NestedKey> {
        try checkCanDecodeValue(forKey: key)

        guard let anyCodingKeyedContainer = try self.nestedContainers()[anyCodingKeyForKey(key)] as? _CBORDecoder.KeyedContainer<AnyCodingKey> else {
            throw DecodingError.dataCorruptedError(forKey: key, in: self, debugDescription: "cannot decode nested container for key: \(key)")
        }
        let container = _CBORDecoder.KeyedContainer<NestedKey>(
            data: anyCodingKeyedContainer.data,
            context: anyCodingKeyedContainer.context
        )
        return KeyedDecodingContainer(container)
    }

    func superDecoder() throws -> any Decoder {
        return _CBORDecoder(data: self.data, context: self.superContext)
    }

    func superDecoder(forKey key: Key) throws -> any Decoder {
        return _CBORDecoder(data: self.data, context: self.superContext.nested(at: key))
    }

    private var superContext: CodingContext<CodableCBORDecoder._Options> {
        CodingContext(options: self.options, currentDepth: self.context.currentDepth + 1)
    }

    fileprivate func anyCodingKeyForKey(_ key: Key) -> AnyCodingKey {
        return AnyCodingKey(key, useStringKey: self.options.useStringKeys)
    }
}

extension _CBORDecoder.KeyedContainer: CBORDecodingContainer {}
