// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MarkovAgent",
    platforms: [
        .macOS("26.0")
    ],
    products: [
        .executable(name: "MarkovAgent", targets: ["MarkovAgent"])
    ],
    targets: [
        .executableTarget(
            name: "MarkovAgent",
            path: "Sources/MarkovAgent",
            resources: [.copy("Focus")],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("Security"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("ScreenCaptureKit"),
                .linkedFramework("ServiceManagement"),
                .linkedFramework("UniformTypeIdentifiers")
            ]
        )
    ]
)
