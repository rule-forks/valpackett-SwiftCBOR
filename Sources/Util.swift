#if canImport(Foundation)
    import Foundation
#endif

final class Util {
}

extension Util {
    static func decodeUtf8(_ bytes: ArraySlice<UInt8>) throws -> String {
        #if canImport(Foundation)
            guard let result = String(bytes: bytes, encoding: .utf8) else {
                throw CBORError.incorrectUTF8String
            }
            return result
        #else
            var result = ""
            var decoder = UTF8()
            var generator = bytes.makeIterator()
            var finished = false
            repeat {
                let decodingResult = decoder.decode(&generator)
                switch decodingResult {
                case .scalarValue(let char):
                    result.append(String(char))

                case .emptyInput:
                    finished = true

                case .error:
                    throw CBORError.incorrectUTF8String
                }
            } while !finished
            return result
        #endif
    }

    static func djb2Hash<S: Swift.Sequence>(_ values: S) -> Int where S.Element == Int {
        values.reduce(5381, { hash, elem in ((hash << 5) &+ hash) &+ elem })
    }
}
