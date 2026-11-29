// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Glyphary",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "GlypharyCore", path: "Sources/Core"),
        .executableTarget(
            name: "Glyphary",
            dependencies: ["GlypharyCore"],
            path: "Sources",
            exclude: ["Core"],
            linkerSettings: [
                .unsafeFlags(["-framework", "AppKit"]),
            ]
        ),
        .testTarget(
            name: "GlypharyTests",
            dependencies: ["GlypharyCore"],
            path: "Tests"
        )
    ]
)
