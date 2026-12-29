// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TodoBar",
    platforms: [.macOS(.v15)],
    targets: [
        .executableTarget(name: "TodoBar", path: "Sources"),
        .testTarget(name: "TodoBarTests", dependencies: ["TodoBar"], path: "Tests"),
    ]
)
