public import Foundation

public class CodableCBOREncoder {
    public var useStringKeys: Bool = false
    public var dateStrategy: DateStrategy = .taggedAsEpochTimestamp
    public var forbidNonStringMapKeys: Bool = false
    public var shouldSortMapKeys: Bool = true
    public var useShortestFloatEncoding: Bool = true
    public var useShortestIntegerEncoding: Bool = true

    struct _Options {
        let useStringKeys: Bool
        let dateStrategy: DateStrategy
        let forbidNonStringMapKeys: Bool
        let shouldSortMapKeys: Bool
        let useShortestFloatEncoding: Bool
        let useShortestIntegerEncoding: Bool

        init(
            useStringKeys: Bool = false,
            dateStrategy: DateStrategy = .taggedAsEpochTimestamp,
            forbidNonStringMapKeys: Bool = false,
            shouldSortMapKeys: Bool = true,
            useShortestFloatEncoding: Bool = true,
            useShortestIntegerEncoding: Bool = true
        ) {
            self.useStringKeys = useStringKeys
            self.dateStrategy = dateStrategy
            self.forbidNonStringMapKeys = forbidNonStringMapKeys
            self.shouldSortMapKeys = shouldSortMapKeys
            self.useShortestFloatEncoding = useShortestFloatEncoding
            self.useShortestIntegerEncoding = useShortestIntegerEncoding
        }

        func toCBOROptions() -> CBOROptions {
            return CBOROptions(
                useStringKeys: self.useStringKeys,
                dateStrategy: self.dateStrategy,
                forbidNonStringMapKeys: self.forbidNonStringMapKeys,
                shouldSortMapKeys: self.shouldSortMapKeys,
                useShortestFloatEncoding: self.useShortestFloatEncoding,
                useShortestIntegerEncoding: self.useShortestIntegerEncoding
            )
        }
    }

    var options: _Options {
        return _Options(
            useStringKeys: self.useStringKeys,
            dateStrategy: self.dateStrategy,
            forbidNonStringMapKeys: self.forbidNonStringMapKeys,
            shouldSortMapKeys: self.shouldSortMapKeys,
            useShortestFloatEncoding: self.useShortestFloatEncoding,
            useShortestIntegerEncoding: self.useShortestIntegerEncoding
        )
    }

    public init() {}

    public func encode(_ value: any Encodable) throws -> Data {
        let encoder = _CBOREncoder(context: CodingContext(options: self.options))
        if let dateVal = value as? Date {
            return Data(CBOR.encodeDate(dateVal, options: self.options.toCBOROptions()))
        } else if let dataVal = value as? Data {
            return Data(CBOR.encodeData(dataVal, options: self.options.toCBOROptions()))
        }
        if options.forbidNonStringMapKeys {
            if let dict = value as? Dictionary<AnyHashable, Any?> {
                guard dict is Dictionary<String, Any?> else {
                    throw CBOREncoderError.nonStringKeyInMap
                }
            }
        }

        try value.encode(to: encoder)
        return encoder.data
    }

    func setOptions(_ newOptions: _Options) {
        self.useStringKeys = newOptions.useStringKeys
        self.dateStrategy = newOptions.dateStrategy
        self.forbidNonStringMapKeys = newOptions.forbidNonStringMapKeys
        self.shouldSortMapKeys = newOptions.shouldSortMapKeys
        self.useShortestFloatEncoding = newOptions.useShortestFloatEncoding
        self.useShortestIntegerEncoding = newOptions.useShortestIntegerEncoding
    }
}

final class _CBOREncoder {
    let context: CodingContext<CodableCBOREncoder._Options>

    var codingPath: [any CodingKey] { context.codingPath }

    var userInfo: [CodingUserInfoKey: Any] { context.userInfo }

    fileprivate var container: (any CBOREncodingContainer)? {
        willSet {
            precondition(self.container == nil)
        }
    }

    var data: Data {
        return container?.data ?? Data()
    }

    init(context: CodingContext<CodableCBOREncoder._Options>) {
        self.context = context
    }
}

extension _CBOREncoder: Encoder {
    fileprivate func assertCanCreateContainer() {
        precondition(self.container == nil)
    }

    func container<Key: CodingKey>(keyedBy type: Key.Type) -> KeyedEncodingContainer<Key> {
        if let container = self.container as? any AnyKeyedContainer {
            return KeyedEncodingContainer(KeyedContainer<Key>(storage: container.storage, context: self.context))
        }
        assertCanCreateContainer()

        let container = KeyedContainer<Key>(context: self.context)
        self.container = container

        return KeyedEncodingContainer(container)
    }

    func unkeyedContainer() -> any UnkeyedEncodingContainer {
        assertCanCreateContainer()

        let container = UnkeyedContainer(context: self.context)
        self.container = container

        return container
    }

    func singleValueContainer() -> any SingleValueEncodingContainer {
        assertCanCreateContainer()

        let container = SingleValueContainer(context: self.context)
        self.container = container

        return container
    }
}

protocol CBOREncodingContainer: AnyObject {
    var data: Data { get }
}

extension _CBOREncoder: CBOREncodingContainer {}
