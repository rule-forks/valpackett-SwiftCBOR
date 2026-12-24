struct CodingContext<Options> {
    var codingPath: [any CodingKey] = []

    var userInfo: [CodingUserInfoKey: Any] = [:]

    let options: Options

    var currentDepth = 0
}

extension CodingContext {
    func nested(at key: some CodingKey) -> Self {
        var nested = self
        nested.codingPath.append(key)
        return nested
    }

    func deeper() -> Self {
        var deeper = self
        deeper.currentDepth += 1
        return deeper
    }

    var unexpectedEndOfData: DecodingError {
        .dataCorrupted(DecodingError.Context(codingPath: codingPath, debugDescription: "Unexpected end of data"))
    }
}
