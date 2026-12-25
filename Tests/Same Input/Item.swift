enum Item {
    static func bytes(_ random: inout Random, depth: Int = 0) -> [UInt8] {
        switch random.number(0...(depth > 3 ? 11 : 17)) {
        case 0: return head(&random, major: 0, value: integer(&random))
        case 1: return head(&random, major: 1, value: integer(&random))
        case 2: return string(&random, major: 2)
        case 3, 4: return string(&random, major: 3)
        case 5: return [random.pick([0xf4, 0xf5, 0xf6, 0xf7, 0xe0, 0xf0, 0xf3])]
        case 6: return [0xf8, UInt8(random.number(0...255))]
        case 7: return [0xf9] + big(UInt64(random.pick([0, 0x8000, 0x3c00, 0x7bff, 0x0001, 0x03ff, 0x7c00, 0xfc00, 0x7e00, 0x7c01, 0xfe01, random.number(0...65535)])), 2)
        case 8: return [0xfa] + big(UInt64(single(&random).bitPattern), 4)
        case 9: return [0xfb] + big(double(&random).bitPattern, 8)
        case 10: return date(&random)
        case 11: return random.chance(94) ? head(&random, major: 0, value: integer(&random)) : odd(&random)
        case 12, 13: return collection(&random, major: 4, depth: depth)
        case 14, 15: return collection(&random, major: 5, depth: depth)
        case 16:
            let tag = random.pick([0, 1, 2, 3, 4, 24, 32, 37, 55799, UInt64.max, integer(&random)])
            return head(&random, major: 6, value: tag) + bytes(&random, depth: depth + 1)
        default:
            let count = random.chance(90) ? random.number(1...8) : random.number(9...200)
            let opening: UInt8 = random.pick([0x81, 0x9f, 0xc6, 0xa1])
            var nested: [UInt8] = []
            for _ in 0..<count {
                nested.append(opening)
                if opening == 0xa1 { nested.append(0x01) }
            }
            nested += bytes(&random, depth: depth + 1)
            if opening == 0x9f { nested += [UInt8](repeating: 0xff, count: count) }
            return nested
        }
    }

    static func integer(_ random: inout Random) -> UInt64 {
        switch random.number(0...3) {
        case 0: UInt64(random.number(0...30))
        case 1: random.pick([23, 24, 255, 256, 65535, 65536, 0xffff_ffff, 0x1_0000_0000])
        case 2: random.pick([127, 128, 32767, 32768, 0x7fff_ffff, 0x8000_0000, UInt64(Int64.max), 1 << 63, UInt64.max])
        default: random.next() >> random.number(0...63)
        }
    }

    static func single(_ random: inout Random) -> Float {
        random.chance(60)
            ? random.pick([0, -0.0, 1, 1.5, -2, 65504, 65505, 65536, 5.9604645e-8, 2.9802322e-8, 6.097555e-5, 0.1, 100000, .infinity, -.infinity, .nan, .signalingNaN, Float(bitPattern: 0x7fc0_2000), Float(bitPattern: 0xffc0_0001), .greatestFiniteMagnitude, .leastNonzeroMagnitude])
            : Float(bitPattern: UInt32(truncatingIfNeeded: random.next()))
    }

    static func double(_ random: inout Random) -> Double {
        switch random.number(0...3) {
        case 0: Double(single(&random))
        case 1: random.pick([0.1, 1e300, -1e-300, 3.4028235677973366e38, 5e-324, .nan, .signalingNaN, Double(bitPattern: 0x7ff8_0000_2000_0000), Double(bitPattern: 0x7ff0_0000_0000_0001), 4_294_967_296, -4_294_967_297.5, 9.3e18])
        case 2: Double(random.number(-4_000_000_000...4_000_000_000)) / Double(random.pick([1, 8, 1000]))
        default: Double(bitPattern: random.next())
        }
    }

    static func big(_ value: UInt64, _ width: Int) -> [UInt8] {
        (0..<width).reversed().map { UInt8(truncatingIfNeeded: value >> (8 * $0)) }
    }

    static func head(_ random: inout Random, major: UInt8, value: UInt64) -> [UInt8] {
        let shortest = value < 24 ? 0 : value <= 0xff ? 1 : value <= 0xffff ? 2 : value <= 0xffff_ffff ? 4 : 8
        let width = random.chance(85) ? shortest : random.pick([1, 2, 4, 8].filter { $0 >= shortest })
        guard width > 0 else { return [major << 5 | UInt8(value)] }
        return [major << 5 | UInt8(23 + (width == 1 ? 1 : width == 2 ? 2 : width == 4 ? 3 : 4))] + big(value, width)
    }

    static func text(_ random: inout Random) -> [UInt8] {
        if random.chance(4) { return random.pick([[0xff], [0xc0, 0xaf], [0xed, 0xa0, 0x80], [0xe2, 0x82], [0xf4, 0x90, 0x80, 0x80]]) }
        let pieces = ["a", "b", "0", "1", " ", "é", "€", "𝄞", "\u{0}", "\u{FEFF}", "__type", "__value", "date_epoch_timestamp", "flag", "name", "e\u{301}"]
        let count = random.chance(95) ? random.number(0...3) : random.number(20...300)
        return Array((0..<count).map { _ in random.pick(pieces) }.joined().utf8)
    }

    static func string(_ random: inout Random, major: UInt8) -> [UInt8] {
        func chunk(_ random: inout Random, _ major: UInt8) -> [UInt8] {
            let content = major == 3 ? text(&random) : (0..<random.number(0...5)).map { _ in UInt8(truncatingIfNeeded: random.next()) }
            return head(&random, major: major, value: UInt64(content.count)) + content
        }
        if random.chance(80) { return chunk(&random, major) }
        var chunks: [UInt8] = [major << 5 | 31]
        for _ in 0..<random.number(0...3) {
            chunks += chunk(&random, random.chance(95) ? major : random.pick([0, 2, 3, 4]))
        }
        if random.chance(3) { chunks += [major << 5 | 31, 0xff] }
        return chunks + [0xff]
    }

    static func date(_ random: inout Random) -> [UInt8] {
        let stamp: [UInt8]
        switch random.number(0...5) {
        case 0: stamp = head(&random, major: 0, value: integer(&random))
        case 1: stamp = head(&random, major: 1, value: integer(&random))
        case 2: stamp = [0xfb] + big(double(&random).bitPattern, 8)
        case 3: stamp = [0xfa] + big(UInt64(single(&random).bitPattern), 4)
        case 4: stamp = [0xf9, 0x3c, 0x00]
        default: stamp = [0x61, 0x31]
        }
        if random.chance(70) { return [0xc1] + stamp }
        let type = [UInt8(0x66)] + Array("__type".utf8) + [0x74] + Array("date_epoch_timestamp".utf8)
        let value = [UInt8(0x67)] + Array("__value".utf8) + stamp
        return [0xa2] + (random.chance(50) ? type + value : value + type)
    }

    static func collection(_ random: inout Random, major: UInt8, depth: Int) -> [UInt8] {
        let count = random.chance(97) ? random.number(0...4) : random.number(20...40)
        var entries: [[UInt8]] = []
        for _ in 0..<count {
            let deeper = count > 4 ? 4 : depth + 1
            var entry: [UInt8] = []
            if major == 5 {
                switch random.number(0...3) {
                case 0: entry = [0x61, UInt8(random.number(0x61...0x66))]
                case 1: entry = head(&random, major: 0, value: UInt64(random.number(0...5)))
                default: entry = bytes(&random, depth: deeper)
                }
            }
            entries.append(entry + bytes(&random, depth: deeper))
        }
        if major == 5, count > 0, random.chance(8) { entries.append(random.pick(entries)) }
        let content = entries.flatMap { $0 }
        if random.chance(20) { return [major << 5 | 31] + content + [0xff] }
        return head(&random, major: major, value: UInt64(entries.count)) + content
    }

    static func odd(_ random: inout Random) -> [UInt8] {
        switch random.number(0...4) {
        case 0: return [0xff]
        case 1: return [UInt8(random.number(0...7)) << 5 | UInt8(random.number(28...30))]
        case 2: return [random.pick([0x1f, 0x3f, 0xdf])]
        case 3:
            let major: UInt8 = random.pick([2, 3, 4, 5])
            let claim = random.pick([1000, 0xffff_ffff, 0x0100_0000_0000, UInt64(Int64.max), 1 << 63, UInt64.max])
            return head(&random, major: major, value: claim) + [0x01, 0x02]
        default: return []
        }
    }

    static func damaged(_ bytes: [UInt8], _ random: inout Random) -> [UInt8] {
        var bytes = bytes
        for _ in 0..<(random.chance(80) ? 1 : 3) {
            let byte = UInt8(truncatingIfNeeded: random.next())
            if bytes.isEmpty { return [byte] }
            let place = random.number(0...(bytes.count - 1))
            switch random.number(0...3) {
            case 0: bytes[place] = byte
            case 1: bytes.insert(byte, at: place)
            case 2: bytes.remove(at: place)
            default: bytes.removeSubrange(place...)
            }
        }
        return bytes
    }
}
