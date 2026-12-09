// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "SwiftDNSBench",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "SwiftDNSBench",
            path: "Sources/SwiftDNSBench",
            linkerSettings: [.linkedFramework("SystemConfiguration")]
        ),
        .testTarget(
            name: "SwiftDNSBenchTests",
            dependencies: ["SwiftDNSBench"],
            path: "Tests/SwiftDNSBenchTests"
        ),
    ]
)
