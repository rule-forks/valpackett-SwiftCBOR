// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "valpackett-SwiftCBOR",
    platforms: [
        .macOS(.v27),
        .iOS(.v27),
        .tvOS(.v27),
        .watchOS(.v27),
        .visionOS(.v27),
    ],
    products: [
        .library(name: "SwiftCBOR", targets: ["SwiftCBOR"])
    ],
    dependencies: [
        .package(url: "https://github.com/rule-codes/ieee-754", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-8949", branch: "main"),
        .package(
            url: "https://github.com/x-sheep/swift-property-based.git",
            revision: "fbc0b8b83afc91e159ed62ba2024da8029ab7c97"
        ),
        .package(url: "https://github.com/rule-codes/product", branch: "main", traits: ["Macro"]),
    ],
    targets: [
        .target(
            name: "SwiftCBOR",
            dependencies: [
                .product(name: "Product Macro", package: "product"),
                .product(name: "IEEE 754", package: "ieee-754"),
                .product(name: "IETF RFC 8949", package: "ietf-rfc-8949"),
            ],
            path: "Sources",
            resources: [.copy("PrivacyInfo.xcprivacy")]
        ),
        .testTarget(
            name: "SwiftCBORTests",
            dependencies: [
                .target(name: "SwiftCBOR"),
                .product(name: "PropertyBased", package: "swift-property-based"),
            ],
            path: "Tests",
            exclude: ["Adapter", "Info.plist", "Same Input"],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "SwiftCBOR Adapter Tests",
            dependencies: [.target(name: "SwiftCBOR")],
            path: "Tests/Adapter"
        ),
    ],
    swiftLanguageModes: [.v6]
)

for target in package.targets where ![.system, .binary, .plugin, .macro, .test].contains(target.type) {
    target.swiftSettings =
        (target.swiftSettings ?? []) + [
            .strictMemorySafety(),
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableExperimentalFeature("Lifetimes"),
            .treatAllWarnings(as: .error),
        ]
}
