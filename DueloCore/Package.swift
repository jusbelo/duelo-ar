// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "DueloCore",
    platforms: [.iOS(.v17), .macOS(.v13)],
    products: [.library(name: "DueloCore", targets: ["DueloCore"])],
    targets: [
        .target(name: "DueloCore"),
        .testTarget(name: "DueloCoreTests", dependencies: ["DueloCore"])
    ]
)
