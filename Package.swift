// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "MemoryMonitor",
    platforms: [
        .macOS(.v12)
    ],
    targets: [
        .executableTarget(
            name: "MemoryMonitor",
            dependencies: [],
            path: ".",
            exclude: ["README.md", "Info.plist", "Package.swift"],
            swiftSettings: [
                .unsafeFlags(["-suppress-warnings"], .when(configuration: .release))
            ]
        )
    ]
)
