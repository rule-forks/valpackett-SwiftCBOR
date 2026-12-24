protocol SwiftCBORStringKey {}

func ensureStringKey<T>(_ keyType: T.Type) throws where T: CBOREncodable {
    guard T.self is any SwiftCBORStringKey.Type else {
        throw CBOREncoderError.nonStringKeyInMap
    }
}

func requireStringKey<T: CBOREncodable>(_ keyType: T.Type) {
    precondition(T.self is any SwiftCBORStringKey.Type, "Map keys that are no strings are forbidden by the options")
}
