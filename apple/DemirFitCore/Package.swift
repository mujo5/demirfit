// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "DemirFitCore",
    platforms: [
        .iOS(.v17),
        .watchOS(.v10),
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "DemirFitCore",
            targets: ["DemirFitCore"]
        )
    ],
    targets: [
        .target(
            name: "DemirFitCore",
            resources: [
                .process("Resources")
            ]
        ),
        .testTarget(
            name: "DemirFitCoreTests",
            dependencies: ["DemirFitCore"]
        )
    ]
)
