// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "NotchCue",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "TopNotch", targets: ["NotchCue"])
    ],
    targets: [
        .executableTarget(
            name: "NotchCue",
            path: "Sources/NotchCue"
        ),
        .testTarget(
            name: "NotchCueTests",
            dependencies: ["NotchCue"],
            path: "Tests/NotchCueTests"
        )
    ]
)
