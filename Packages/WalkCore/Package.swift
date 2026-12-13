// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "WalkCore",
    platforms: [.macOS(.v14)],
    products: [.library(name: "WalkCore", targets: ["WalkCore"])],
    targets: [
        .target(name: "WalkCore", resources: [.process("Resources")]),
        .testTarget(name: "WalkCoreTests", dependencies: ["WalkCore"]),
    ]
)
