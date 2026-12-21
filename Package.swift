// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ResizeImageCore",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "ResizeImageCore", targets: ["ResizeImageCore"])
    ],
    targets: [
        .target(
            name: "ResizeImageCore",
            path: "Sources/ResizeImageCore"
        ),
        .testTarget(
            name: "ResizeImageCoreTests",
            dependencies: ["ResizeImageCore"],
            path: "Tests/ResizeImageCoreTests"
        )
    ]
)
