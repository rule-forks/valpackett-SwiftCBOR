public protocol CBORInputStream {
    mutating func popByte() throws -> UInt8
    mutating func popBytes(_ n: Int) throws -> ArraySlice<UInt8>
}
