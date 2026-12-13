// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MenuClearCore",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .library(
            name: "MenuClearCore",
            targets: ["MenuClearCore"]
        )
    ],
    targets: [
        .target(
            name: "MenuClearCore",
            swiftSettings: [
                .enableUpcomingFeature("StrictConcurrency")
            ]
        ),
        .testTarget(
            name: "MenuClearCoreTests",
            dependencies: ["MenuClearCore"]
        )
    ]
)
