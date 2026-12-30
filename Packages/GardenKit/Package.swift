// swift-tools-version: 6.0
import PackageDescription
let package = Package(
    name: "GardenKit",
    platforms: [.iOS(.v18), .watchOS(.v11), .macOS(.v15)],
    products: [.library(name: "GardenKit", targets: ["GardenKit"])],
    targets: [
        .target(name: "GardenKit", resources: [.process("Resources")]),
        .testTarget(name: "GardenKitTests", dependencies: ["GardenKit"], resources: [.process("Fixtures")]),
    ],
    swiftLanguageModes: [.v5]
)
