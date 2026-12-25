import SwiftCBOR

Same(
    make: Input.init,
    show: \.shown,
    causes: Input.causes,
    operations: [
        ("read one item", { try Reading.item($0.bytes, $0.options) }),
        ("read every item", { try Reading.items($0) }),
        ("read with a limit", { try Reading.limited($0) }),
        ("read into a probe", { try Reading.probed($0) }),
        ("read into Codable values", { try Reading.typed($0) }),
        ("write what was read, and read it again", { try Writing.again($0) }),
        ("write a Codable value, and read it again", { try Writing.record($0) }),
        ("write single values", { try Writing.parts($0) }),
    ]
).run()
