// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DivvaCore",
    platforms: [.macOS(.v14)],
    products: [.library(name: "DivvaCore", targets: ["DivvaCore"])],
    targets: [
        .target(name: "DivvaCore"),
        .testTarget(name: "DivvaCoreTests", dependencies: ["DivvaCore"]),
    ]
)
