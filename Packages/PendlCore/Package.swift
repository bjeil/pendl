// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "PendlCore",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "PendlCore",
            targets: ["PendlCore"]
        )
    ],
    targets: [
        .target(
            name: "PendlCore",
            path: "Sources/PendlCore"
        ),
        .testTarget(
            name: "PendlCoreTests",
            dependencies: ["PendlCore"],
            path: "Tests/PendlCoreTests"
        )
    ]
)
