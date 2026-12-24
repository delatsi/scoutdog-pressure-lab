// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "PressureCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "PressureCore", targets: ["PressureCore"])],
    targets: [
        .target(name: "PressureCore"),
        .testTarget(name: "PressureCoreTests", dependencies: ["PressureCore"]),
    ]
)
