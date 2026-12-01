// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "AutoClick",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "AutoClick",
            path: "Sources/AutoClick",
            linkerSettings: [
                .linkedFramework("Carbon"),
                .linkedFramework("ApplicationServices"),
            ]
        )
    ]
)
