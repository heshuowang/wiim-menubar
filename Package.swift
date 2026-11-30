// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "WiiMBar",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "WiiMBar",
            path: "Sources/WiiMBar",
            linkerSettings: [.linkedFramework("Carbon")]
        ),
    ]
)
