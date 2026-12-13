// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "BLEScan",
    platforms: [.macOS(.v14)],
    targets: [.executableTarget(name: "BLEScan", swiftSettings: [.swiftLanguageMode(.v5)])]
)
