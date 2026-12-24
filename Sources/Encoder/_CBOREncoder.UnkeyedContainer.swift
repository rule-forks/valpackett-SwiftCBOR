import Foundation
import IETF_RFC_8949

extension _CBOREncoder {
    final class UnkeyedContainer {
        private var storage: [any CBOREncodingContainer] = []

        var count: Int {
            return storage.count
        }

        let context: CodingContext<CodableCBOREncoder._Options>

        var codingPath: [any CodingKey] { context.codingPath }

        var userInfo: [CodingUserInfoKey: Any] { context.userInfo }

        var options: CodableCBOREncoder._Options { context.options }

        var nestedContext: CodingContext<CodableCBOREncoder._Options> {
            self.context.nested(at: AnyCodingKey(intValue: self.count))
        }

        init(context: CodingContext<CodableCBOREncoder._Options>) {
            self.context = context
        }
    }
}

extension _CBOREncoder.UnkeyedContainer: UnkeyedEncodingContainer {
    func encodeNil() throws {
        var container = self.nestedSingleValueContainer()
        try container.encodeNil()
    }

    func encode<T: Encodable>(_ value: T) throws {
        var container = self.nestedSingleValueContainer()
        try container.encode(value)
    }

    private func nestedSingleValueContainer() -> any SingleValueEncodingContainer {
        let container = _CBOREncoder.SingleValueContainer(context: self.nestedContext)
        self.storage.append(container)

        return container
    }

    func nestedContainer<NestedKey: CodingKey>(keyedBy keyType: NestedKey.Type) -> KeyedEncodingContainer<NestedKey> {
        let container = _CBOREncoder.KeyedContainer<NestedKey>(context: self.nestedContext)
        self.storage.append(container)

        return KeyedEncodingContainer(container)
    }

    func nestedUnkeyedContainer() -> any UnkeyedEncodingContainer {
        let container = _CBOREncoder.UnkeyedContainer(context: self.nestedContext)
        self.storage.append(container)

        return container
    }

    func superEncoder() -> any Encoder {
        let encoder = _CBOREncoder(context: self.nestedContext)
        self.storage.append(encoder)
        return encoder
    }
}

extension _CBOREncoder.UnkeyedContainer: CBOREncodingContainer {
    var data: Data {
        var data = IETF.RFC.`8949`.Token.array(IETF.RFC.`8949`.Length(storage.count)).bytes
        for container in storage {
            data.append(contentsOf: container.data)
        }
        return Data(data)
    }
}
