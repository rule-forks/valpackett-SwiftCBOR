public struct CBOROptions {
    let useStringKeys: Bool
    let dateStrategy: DateStrategy
    let forbidNonStringMapKeys: Bool
    let maximumDepth: Int
    let shouldSortMapKeys: Bool
    let useShortestFloatEncoding: Bool
    let useShortestIntegerEncoding: Bool
    let rejectDuplicateMapKeys: Bool

    public init(
        useStringKeys: Bool = false,
        dateStrategy: DateStrategy = .taggedAsEpochTimestamp,
        forbidNonStringMapKeys: Bool = false,
        maximumDepth: Int = .max,
        shouldSortMapKeys: Bool = true,
        useShortestFloatEncoding: Bool = true,
        useShortestIntegerEncoding: Bool = true,
        rejectDuplicateMapKeys: Bool = false
    ) {
        self.useStringKeys = useStringKeys
        self.dateStrategy = dateStrategy
        self.forbidNonStringMapKeys = forbidNonStringMapKeys
        self.maximumDepth = maximumDepth
        self.shouldSortMapKeys = shouldSortMapKeys
        self.useShortestFloatEncoding = useShortestFloatEncoding
        self.useShortestIntegerEncoding = useShortestIntegerEncoding
        self.rejectDuplicateMapKeys = rejectDuplicateMapKeys
    }
}

extension String: SwiftCBORStringKey {}

extension CBOROptions {

    func toCodableEncoderOptions() -> CodableCBOREncoder._Options {
        return CodableCBOREncoder._Options(
            useStringKeys: self.useStringKeys,
            dateStrategy: self.dateStrategy,
            forbidNonStringMapKeys: self.forbidNonStringMapKeys,
            shouldSortMapKeys: self.shouldSortMapKeys,
            useShortestFloatEncoding: self.useShortestFloatEncoding,
            useShortestIntegerEncoding: self.useShortestIntegerEncoding
        )
    }

    func toCodableDecoderOptions() -> CodableCBORDecoder._Options {
        return CodableCBORDecoder._Options(
            useStringKeys: self.useStringKeys,
            dateStrategy: self.dateStrategy,
            maximumDepth: self.maximumDepth
        )
    }
}
