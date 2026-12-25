extension Input {
    static let causes: [(name: String, without: (Input) -> Input)] = [
        (
            "an integer that does not fit the type asked for",
            { input in
                var input = input
                input.bytes = Heads.changed(input.bytes) { major, argument in major < 2 ? min(argument, 5) : argument }
                input.bytes = Heads.scanned(input.bytes, initials: [0x1b, 0x3b], over: UInt64(Int.max), to: 5)
                input.asks = false
                return input
            }
        ),
        (
            "a count of items that Int cannot hold",
            { input in
                var input = input
                input.bytes = Heads.scanned(input.bytes, initials: [0x9b, 0xbb], over: UInt64(Int.max / 2), to: 1)
                return input
            }
        ),
    ]
}
