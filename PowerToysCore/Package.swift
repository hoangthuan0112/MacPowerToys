// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PowerToysCore",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .library(
            name: "PowerToysCore",
            targets: ["PowerToysCore"]
        )
    ],
    targets: [
        .target(
            name: "PowerToysCore"
        ),
        .testTarget(
            name: "PowerToysCoreTests",
            dependencies: ["PowerToysCore"]
        )
    ]
)
