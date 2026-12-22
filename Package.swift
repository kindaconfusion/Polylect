// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "Polylect",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
    ],
    products: [
        // An xtool project should contain exactly one library product,
        // representing the main app.
        .library(
            name: "Polylect",
            targets: ["Polylect"]
        ),
    ],
    dependencies: [
        .package(
            url: "https://github.com/MacPaw/OpenAI.git",
            from: "0.4.0"
        ),
    ],
    targets: [
        .target(
            name: "Polylect",
            dependencies: [
                .product(name: "OpenAI", package: "OpenAI"),
            ]
        ),
        .testTarget(
            name: "PolylectTests",
            dependencies: ["Polylect"]
        ),
    ]
)
