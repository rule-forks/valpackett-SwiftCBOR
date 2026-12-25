enum Heads {
    static func changed(_ bytes: [UInt8], _ change: (_ major: UInt8, _ argument: UInt64) -> UInt64) -> [UInt8] {
        walked(walked(bytes, simple: 1, change), simple: 0, change)
    }

    static func scanned(_ bytes: [UInt8], initials: [UInt8], over limit: UInt64, to argument: UInt64) -> [UInt8] {
        var bytes = bytes
        for place in bytes.indices where initials.contains(bytes[place]) && place + 8 < bytes.count {
            let read = bytes[(place + 1)...(place + 8)].reduce(0) { $0 << 8 | UInt64($1) }
            if read > limit { bytes.replaceSubrange((place + 1)...(place + 8), with: Item.big(argument, 8)) }
        }
        return bytes
    }

    private static func walked(_ bytes: [UInt8], simple: Int, _ change: (UInt8, UInt64) -> UInt64) -> [UInt8] {
        var bytes = bytes
        var place = 0
        while place < bytes.count {
            let (major, information) = (bytes[place] >> 5, bytes[place] & 0x1f)
            let width = bytes[place] == 0xf8 ? simple : (24...27).contains(information) ? 1 << Int(information - 24) : 0
            guard place + width < bytes.count else { break }
            var argument = width == 0 ? UInt64(information) : bytes[(place + 1)...(place + width)].reduce(0) { $0 << 8 | UInt64($1) }
            if information < 28, bytes[place] != 0xf8 {
                let changed = change(major, argument)
                if changed != argument {
                    argument = changed
                    if width == 0 {
                        bytes[place] = major << 5 | UInt8(changed)
                    } else {
                        bytes.replaceSubrange((place + 1)...(place + width), with: Item.big(changed, width))
                    }
                }
            }
            place += 1 + width
            if major == 2 || major == 3, information < 28 {
                let end = place + Int(min(argument, UInt64(bytes.count - place)))
                if major == 2 {
                    for index in place..<end { bytes[index] = UInt8(min(UInt64(bytes[index]), change(0, UInt64(bytes[index])))) }
                }
                place = end
            }
        }
        return bytes
    }

    static func largest(_ bytes: [UInt8]) -> UInt64 {
        var largest: UInt64 = 0
        _ = changed(bytes) { major, argument in
            if major < 2 { largest = max(largest, argument) }
            return argument
        }
        return largest
    }
}
