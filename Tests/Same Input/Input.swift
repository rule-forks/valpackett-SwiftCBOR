import Foundation
import SwiftCBOR

struct Input {
    var bytes: [UInt8]
    var record: Record
    var depth: Int
    var strings: Bool
    var annotated: Bool
    var forbids: Bool
    var sorts: Bool
    var floats: Bool
    var integers: Bool
    var rejects: Bool
    var asks: Bool

    init(_ random: inout Random) {
        bytes = []
        record = Record(&random)
        depth = random.pick([0, 1, 2, 3, 5, 8, 64, .max])
        strings = random.chance(50)
        annotated = random.chance(30)
        forbids = random.chance(10)
        sorts = random.chance(80)
        floats = random.chance(70)
        integers = random.chance(70)
        rejects = random.chance(30)
        asks = random.chance(10)
        bytes = random.chance(30) ? Shaped.record(&random) : Item.bytes(&random)
        if random.chance(8) { bytes += Item.bytes(&random) }
        if random.chance(25) { bytes = Item.damaged(bytes, &random) }
    }

    var dates: DateStrategy { annotated ? .annotatedMap : .taggedAsEpochTimestamp }

    var options: CBOROptions {
        CBOROptions(
            useStringKeys: strings,
            dateStrategy: dates,
            forbidNonStringMapKeys: forbids,
            shouldSortMapKeys: sorts,
            useShortestFloatEncoding: floats,
            useShortestIntegerEncoding: integers
        )
    }

    var shown: String {
        "bytes \(bytes.map { String(format: "%02x", $0) }.joined()), depth \(depth), strings \(strings), annotated \(annotated), "
            + "forbids \(forbids), sorts \(sorts), floats \(floats), integers \(integers), rejects \(rejects), asks \(asks), record \(record.described)"
    }
}
