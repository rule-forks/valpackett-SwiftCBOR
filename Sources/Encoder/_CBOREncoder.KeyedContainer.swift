import Foundation
import IETF_RFC_8949

extension _CBOREncoder {
    final class KeyedContainer<Key: CodingKey>: AnyKeyedContainer {
        var storage: KeyedContainerStorage

        let context: CodingContext<CodableCBOREncoder._Options>

        var codingPath: [any CodingKey] { context.codingPath }

        var userInfo: [CodingUserInfoKey: Any] { context.userInfo }

        var options: CodableCBOREncoder._Options { context.options }

        init(storage: KeyedContainerStorage = KeyedContainerStorage(), context: CodingContext<CodableCBOREncoder._Options>) {
            self.storage = storage
            self.context = context
        }
    }
}

extension _CBOREncoder.KeyedContainer: KeyedEncodingContainerProtocol {
    func encodeNil(forKey key: Key) throws {
        var container = self.nestedSingleValueContainer(forKey: key)
        try container.encodeNil()
    }

    func encode<T: Encodable>(_ value: T, forKey key: Key) throws {
        var container = self.nestedSingleValueContainer(forKey: key)
        try container.encode(value)
    }

    private func nestedSingleValueContainer(forKey key: Key) -> any SingleValueEncodingContainer {
        let container = _CBOREncoder.SingleValueContainer(
            context: self.context.nested(at: key)
        )
        self.storage.entries[anyCodingKeyForKey(key)] = container
        return container
    }

    func nestedUnkeyedContainer(forKey key: Key) -> any UnkeyedEncodingContainer {
        let container = _CBOREncoder.UnkeyedContainer(
            context: self.context.nested(at: key)
        )
        self.storage.entries[anyCodingKeyForKey(key)] = container
        return container
    }

    func nestedContainer<NestedKey: CodingKey>(keyedBy keyType: NestedKey.Type, forKey key: Key) -> KeyedEncodingContainer<NestedKey> {
        let container = _CBOREncoder.KeyedContainer<NestedKey>(
            context: self.context.nested(at: key)
        )
        self.storage.entries[anyCodingKeyForKey(key)] = container
        return KeyedEncodingContainer(container)
    }

    fileprivate func anyCodingKeyForKey(_ key: Key) -> AnyCodingKey {
        return AnyCodingKey(key, useStringKey: self.options.useStringKeys)
    }

    func superEncoder() -> any Encoder {
        let superKey = AnyCodingKey(stringValue: "super")
        let encoder = _CBOREncoder(context: self.context.nested(at: superKey))
        self.storage.entries[superKey] = encoder
        return encoder
    }

    func superEncoder(forKey key: Key) -> any Encoder {
        let encoder = _CBOREncoder(context: self.context.nested(at: key))
        self.storage.entries[anyCodingKeyForKey(key)] = encoder
        return encoder
    }
}

extension _CBOREncoder.KeyedContainer: CBOREncodingContainer {
    var data: Data {
        var data = IETF.RFC.`8949`.Token.map(IETF.RFC.`8949`.Length(storage.entries.count)).bytes
        func encodeKey(_ key: AnyCodingKey) -> [UInt8] {
            if let intValue = key.intValue {
                return intValue.encode(options: options.toCBOROptions())
            }
            return CBOR.encodeString(key.stringValue, options: options.toCBOROptions())
        }
        if options.shouldSortMapKeys {
            let entries = storage.entries.map { key, container in
                (encodedKey: encodeKey(key), container: container)
            }.sorted {
                $0.encodedKey.lexicographicallyPrecedes($1.encodedKey)
            }
            for entry in entries {
                data.append(contentsOf: entry.encodedKey)
                data.append(contentsOf: entry.container.data)
            }
        } else {
            for (key, container) in storage.entries {
                data.append(contentsOf: encodeKey(key))
                data.append(contentsOf: container.data)
            }
        }

        return Data(data)
    }
}
