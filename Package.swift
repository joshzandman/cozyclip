// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "CozyClip",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "CozyClip", targets: ["CozyClip"]),
        .library(name: "CozyClipCore", targets: ["CozyClipCore"])
    ],
    targets: [
        .target(
            name: "CozyClipCore",
            path: "Sources/CozyClipCore"
        ),
        .executableTarget(
            name: "CozyClip",
            dependencies: ["CozyClipCore"],
            path: "Sources/CozyClip"
        ),
        .testTarget(
            name: "CozyClipCoreTests",
            dependencies: ["CozyClipCore"],
            path: "Tests/CozyClipCoreTests"
        )
    ]
)
