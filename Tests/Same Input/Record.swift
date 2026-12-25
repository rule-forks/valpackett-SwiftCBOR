import Foundation

struct Record: Codable {
    enum Choice: Codable {
        case none
        case number(Int)
        case pair(first: String, second: Double?)
    }

    enum Name: String, Codable, CodingKeyRepresentable {
        case one, two, three
    }

    var flag: Bool
    var small: Int8
    var number: Int
    var wide: UInt64
    var single: Float
    var double: Double
    var text: String
    var data: Data
    var date: Date
    var list: [Int]
    var bytes: [UInt8]
    var named: [String: Int]
    var numbered: [Int: String]
    var keyed: [Name: Bool]
    var maybe: Double?
    var choice: Choice
    var children: [Record]

    init(_ random: inout Random, depth: Int = 0) {
        flag = random.chance(50)
        small = Int8(truncatingIfNeeded: random.next())
        number = Int(truncatingIfNeeded: Item.integer(&random))
        wide = Item.integer(&random)
        single = Item.single(&random)
        double = Item.double(&random)
        text = String(decoding: Item.text(&random), as: UTF8.self)
        data = Data(Item.text(&random))
        let seconds = Double(random.number(-4_000_000_000...8_000_000_000)) / Double(random.pick([1, 8, 1000]))
        date = Date(timeIntervalSince1970: random.chance(1) ? random.pick([1e19, -1e19, .infinity, .nan]) : seconds)
        list = (0..<random.number(0...3)).map { _ in Int(truncatingIfNeeded: Item.integer(&random)) }
        bytes = Item.text(&random)
        named = [:]
        numbered = [:]
        keyed = [:]
        for _ in 0..<random.number(0...3) {
            named[String(decoding: Item.text(&random), as: UTF8.self)] = random.number(-100...100)
            numbered[random.number(-30...300)] = String(random.number(0...9))
            keyed[random.pick([Name.one, .two, .three])] = random.chance(50)
        }
        maybe = random.chance(50) ? Item.double(&random) : nil
        switch random.number(0...2) {
        case 0: choice = .none
        case 1: choice = .number(random.number(-1000...1000))
        default: choice = .pair(first: "x", second: random.chance(50) ? 1.5 : nil)
        }
        children = depth < 2 && random.chance(25) ? [Record(&random, depth: depth + 1)] : []
    }

    var described: String {
        let named = named.sorted { $0.key.utf8.lexicographicallyPrecedes($1.key.utf8) }.map { "\($0.key.debugDescription):\($0.value)" }
        let numbered = numbered.sorted { $0.key < $1.key }.map { "\($0.key):\($0.value)" }
        let keyed = keyed.sorted { $0.key.rawValue < $1.key.rawValue }.map { "\($0.key):\($0.value)" }
        return "\(flag) \(small) \(number) \(wide) \(single.bitPattern) \(double.bitPattern) \(text.debugDescription) \(Array(data)) "
            + "\(date.timeIntervalSinceReferenceDate.bitPattern) \(list) \(bytes) \(named) \(numbered) \(keyed) "
            + "\(maybe.map { "\($0.bitPattern)" } ?? "nil") \(choice) [\(children.map(\.described).joined(separator: ", "))]"
    }
}
