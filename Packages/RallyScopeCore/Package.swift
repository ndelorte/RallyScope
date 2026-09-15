// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "RallyScopeCore",
    platforms: [
        .iOS(.v16),
        .macOS(.v13),
        .watchOS(.v9),
    ],
    products: [
        .library(name: "RallyScopeCore", targets: ["RallyScopeCore"])
    ],
    targets: [
        .target(
            name: "RallyScopeCore",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "RallyScopeCoreTests",
            dependencies: ["RallyScopeCore"]
        ),
    ]
)
