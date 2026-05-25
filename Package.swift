// swift-tools-version: 5.10

import PackageDescription

let package = Package(
    name: "Lingograph",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(name: "Lingograph", targets: ["Lingograph"]),
        .executable(name: "LingographPreviewApp", targets: ["LingographPreviewApp"])
    ],
    targets: [
        .target(name: "Lingograph"),
        .executableTarget(name: "LingographPreviewApp", dependencies: ["Lingograph"]),
        .testTarget(name: "LingographTests", dependencies: ["Lingograph"])
    ]
)
