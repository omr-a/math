// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Rim",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(name: "Rim", path: "Sources/Rim")
    ]
)
