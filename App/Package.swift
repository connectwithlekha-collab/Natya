// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "Natya",
    platforms: [.macOS(.v14)],
    dependencies: [
        .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.6.0")
    ],
    targets: [
        .executableTarget(
            name: "Natya",
            dependencies: [.product(name: "Sparkle", package: "Sparkle")],
            path: "Sources/Natya",
            resources: [
                .copy("Resources/Fonts"),
                .copy("Resources/Images"),
                .copy("Resources/Voice")
            ]
        )
    ]
)
