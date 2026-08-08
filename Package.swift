// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "Dexcom",
    platforms: [
        .macOS(.v13),
        .iOS(.v16),
    ],
    products: [
        .library(
            name: "Dexcom",
            targets: ["Dexcom"]
        ),
        .library(
            name: "Libre",
            targets: ["Libre"]
        ),
        .library(
            name: "CGMKit",
            targets: ["CGMKit"]
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-crypto.git", "3.0.0"..<"5.0.0"),
    ],
    targets: [
        .target(
            name: "CGMKit",
            swiftSettings: [
                .swiftLanguageMode(.v6),
            ]
        ),
        .target(
            name: "Dexcom",
            dependencies: ["CGMKit"],
            swiftSettings: [
                .swiftLanguageMode(.v6),
            ]
        ),
        .target(
            name: "Libre",
            dependencies: [
                "CGMKit",
                .product(name: "Crypto", package: "swift-crypto"),
            ],
            swiftSettings: [
                .swiftLanguageMode(.v6),
            ]
        ),
        .testTarget(
            name: "CGMKitTests",
            dependencies: ["CGMKit"],
            swiftSettings: [
                .swiftLanguageMode(.v6),
            ]
        ),
        .testTarget(
            name: "DexcomTests",
            dependencies: ["Dexcom"],
            swiftSettings: [
                .swiftLanguageMode(.v6),
            ]
        ),
        .testTarget(
            name: "LibreTests",
            dependencies: ["Libre"],
            swiftSettings: [
                .swiftLanguageMode(.v6),
            ]
        ),
    ]
)
