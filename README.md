# valpackett-SwiftCBOR

A fork of [valpackett/SwiftCBOR](https://github.com/valpackett/SwiftCBOR) 0.7.1: its API over rule.codes' packages. Not affiliated with valpackett.

The original is the work of valpackett, under the Unlicense, and is available at the link above. Its code in this fork keeps that licence and its notice (`UNLICENSE`). rule.codes' own code is under the AGPL 3.0 only, so the package as a whole is under the AGPL 3.0 (`LICENSE`), or under the [commercial licence](https://rule.codes/licence), which is not on sale yet.

The API of [SwiftCBOR](https://github.com/valpackett/SwiftCBOR) 0.7.1, over rule.codes.

Code that is written against the original builds against this package when its manifest changes the lines below. The module is still `SwiftCBOR`, and the original's own tests pass against it.

| The original's name | What gives it here |
|---|---|
| Every head that is read or written: the kind of an item, its length, its tag and the width of its number | `Reader`, `Token` and `append(head:)` of rule.codes' [ietf-rfc-8949](https://github.com/rule-codes/ietf-rfc-8949) |
| `encodeHalf`, the shortest form of a float, and reading a half float | the conversions of `Binary16` in rule.codes' [ieee-754](https://github.com/rule-codes/ieee-754) |
| `CBOR`, `CBOREncodable`, `CBOROptions`, the dates, and the containers behind `CodableCBOREncoder` and `CodableCBORDecoder` | the original's code: its cases, its options and its errors are its own |

```swift
// The original
.package(url: "https://github.com/valpackett/SwiftCBOR.git", .upToNextMinor(from: "0.7.1"))
.product(name: "SwiftCBOR", package: "SwiftCBOR")

// This fork
.package(url: "https://github.com/rule-forks/valpackett-SwiftCBOR", branch: "main")
.product(name: "SwiftCBOR", package: "valpackett-SwiftCBOR")
```

On Apple platforms the manifest also declares at least version 27 for each platform it builds for, because this package does:

```swift
platforms: [.macOS("27.0"), .iOS("27.0")]
```

SwiftPM names a package by the last part of its URL, so the `package:` name changes in every product the manifest takes from it. A target that takes the original by the name `"SwiftCBOR"` alone also changes to `.product(…)` as above: SwiftPM accepts the short name only where the package has the product's name.

Where another dependency still takes the original, the root package also sets a mirror, with the original's URL exactly as that dependency writes it, `.git` included:

```sh
swift package config set-mirror --original https://github.com/valpackett/SwiftCBOR.git --mirror https://github.com/rule-forks/valpackett-SwiftCBOR
```

This works for a dependency that writes `.product(name: "SwiftCBOR", package: "SwiftCBOR")`. It does not work for one that writes `"SwiftCBOR"` alone, because SwiftPM then finds no package of that name; that dependency must change its manifest first. Without a mirror SwiftPM refuses two packages with the same module.

On Apple platforms a mirror helps only where the package that takes the original declares version 27 too: SwiftPM refuses a package that depends on one with a higher minimum version than its own. Most libraries declare a lower one, and such a library needs a fork of its own before it can stand beside this one there. Linux has no such limit.

Name the branch `main`: there are no version tags until rule.codes' packages have theirs. It builds with Swift 6.4 for Linux and for macOS, iOS, tvOS, watchOS and visionOS 27.

Some malformed input stops the original's process where this package throws an error: an array or a map that claims more items than `Int` can count, and an integer that does not fit the type a `Codable` value asks for.

No rule.codes package depends on this one.

## What differs from SwiftCBOR

- input `an integer that does not fit the type asked for`: a `Codable` value gets a `DecodingError` here. SwiftCBOR stops the process.
- input `a count of items that Int cannot hold`: a `Codable` value gets an error here, or an empty array where the count lies in an array inside it. SwiftCBOR stops the process. Bytes that neither decoder reads as a head, such as a byte-order mark inside a text, can be read as such a count.

## Notice

The names, the tests and the code marked above as the original's come from SwiftCBOR, whose authors gave it to the public domain with the text in `UNLICENSE`.

## License

- rule.codes' own code: the AGPL 3.0 only (`LICENSE`), or the [commercial licence](https://rule.codes/licence), which is not on sale yet.
- The original's code: the Unlicense (`UNLICENSE`).
