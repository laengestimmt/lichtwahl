// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "LichtwahlCore",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "LichtwahlCore", path: "Lichtwahl/Core"),
        .testTarget(name: "LichtwahlCoreTests", dependencies: ["LichtwahlCore"])
    ]
)
