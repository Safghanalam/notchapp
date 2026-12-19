// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "GlassNotch",
    platforms: [
        .macOS(.v26)
    ],
    products: [
        .executable(name: "GlassNotch", targets: ["GlassNotch"])
    ],
    targets: [
        .target(
            name: "GlassNotchCore",
            path: "Sources/GlassNotchCore",
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("EventKit"),
                .linkedFramework("QuickLookUI"),
                .linkedFramework("QuickLookThumbnailing"),
                .linkedFramework("ServiceManagement"),
                .linkedFramework("UniformTypeIdentifiers"),
                .linkedFramework("ApplicationServices")
            ]
        ),
        .executableTarget(
            name: "GlassNotch",
            dependencies: ["GlassNotchCore"],
            path: "Sources/GlassNotch",
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        ),
        .testTarget(
            name: "GlassNotchTests",
            dependencies: ["GlassNotchCore"],
            path: "Tests/GlassNotchTests",
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        )
    ]
)
