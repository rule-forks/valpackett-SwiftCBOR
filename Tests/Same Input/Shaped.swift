enum Shaped {
    static func record(_ random: inout Random, depth: Int = 0) -> [UInt8] {
        func signed(_ random: inout Random, _ range: ClosedRange<Int>) -> [UInt8] {
            let value = random.number(range)
            return value < 0 ? Item.head(&random, major: 1, value: UInt64(-1 - value)) : Item.head(&random, major: 0, value: UInt64(value))
        }
        func bool(_ random: inout Random) -> [UInt8] { [random.chance(50) ? 0xf5 : 0xf4] }
        func string(_ random: inout Random) -> [UInt8] {
            if random.chance(2) { return Item.string(&random, major: 3) }
            let content = Item.text(&random)
            return Item.head(&random, major: 3, value: UInt64(content.count)) + content
        }
        func data(_ random: inout Random) -> [UInt8] {
            if random.chance(4) { return Item.string(&random, major: 2) }
            let content = (0..<random.number(0...5)).map { _ in UInt8(random.number(0...255)) }
            return Item.head(&random, major: 2, value: UInt64(content.count)) + content
        }
        func double(_ random: inout Random) -> [UInt8] { [0xfb] + Item.big(Item.double(&random).bitPattern, 8) }
        func list(_ random: inout Random, _ item: (inout Random) -> [UInt8]) -> [UInt8] {
            let items = (0..<random.number(0...3)).map { _ in item(&random) }
            if random.chance(15) { return [0x9f] + items.flatMap { $0 } + [0xff] }
            return Item.head(&random, major: 4, value: UInt64(items.count)) + items.flatMap { $0 }
        }
        func map(_ random: inout Random, _ entries: [([UInt8], [UInt8])]) -> [UInt8] {
            let content = entries.flatMap { $0.0 + $0.1 }
            if random.chance(10) { return [0xbf] + content + [0xff] }
            return Item.head(&random, major: 5, value: UInt64(entries.count)) + content
        }
        func key(_ random: inout Random, _ name: String) -> [UInt8] {
            Item.head(&random, major: 3, value: UInt64(name.utf8.count)) + Array(name.utf8)
        }

        var fields: [(String, [UInt8])] = []
        fields.append(("flag", bool(&random)))
        fields.append(("small", signed(&random, -128...127)))
        fields.append(("number", signed(&random, -1_000_000_000_000...1_000_000_000_000)))
        fields.append(("wide", Item.head(&random, major: 0, value: Item.integer(&random))))
        fields.append(("single", random.chance(50) ? [0xfa] + Item.big(UInt64(Item.single(&random).bitPattern), 4) : [0xf9, 0x3e, 0x00]))
        fields.append(("double", double(&random)))
        fields.append(("text", string(&random)))
        fields.append(("data", data(&random)))
        fields.append(("date", random.chance(85) ? [0xc1] + signed(&random, -4_000_000_000...4_000_000_000) : Item.date(&random)))
        fields.append(("list", list(&random) { signed(&$0, -300...300) }))
        fields.append(("bytes", random.chance(50) ? data(&random) : list(&random) { signed(&$0, 0...255) }))
        var named: [([UInt8], [UInt8])] = []
        var numbered: [([UInt8], [UInt8])] = []
        var keyed: [([UInt8], [UInt8])] = []
        for _ in 0..<random.number(0...3) {
            named.append((string(&random), signed(&random, -100...100)))
            numbered.append((random.chance(70) ? signed(&random, -30...300) : key(&random, String(random.number(0...9))), string(&random)))
            keyed.append((key(&random, random.chance(97) ? random.pick(["one", "two", "three"]) : "four"), bool(&random)))
        }
        fields.append(("named", map(&random, named)))
        fields.append(("numbered", map(&random, numbered)))
        fields.append(("keyed", map(&random, keyed)))
        if random.chance(60) { fields.append(("maybe", random.chance(80) ? double(&random) : [0xf6])) }
        let choice: ([UInt8], [UInt8])
        switch random.number(0...2) {
        case 0: choice = (key(&random, "none"), map(&random, []))
        case 1: choice = (key(&random, "number"), map(&random, [(key(&random, "_0"), signed(&random, -1000...1000))]))
        default: choice = (key(&random, "pair"), map(&random, [(key(&random, "first"), string(&random)), (key(&random, "second"), double(&random))]))
        }
        fields.append(("choice", map(&random, [choice])))
        fields.append(("children", depth < 2 && random.chance(25) ? [0x81] + record(&random, depth: depth + 1) : [0x80]))
        if random.chance(8) { fields.remove(at: random.number(0...(fields.count - 1))) }
        if random.chance(8) {
            let place = random.number(0...(fields.count - 1))
            fields[place].1 = Item.bytes(&random, depth: 2)
        }
        for place in fields.indices.dropFirst() where random.chance(30) {
            fields.swapAt(place, random.number(0...place))
        }
        var entries: [([UInt8], [UInt8])] = []
        for (name, value) in fields { entries.append((key(&random, name), value)) }
        return map(&random, entries)
    }
}
