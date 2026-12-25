// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "Polylect",
    platforms: [
        .iOS(.v26),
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
                .target(name: "CSQLite", condition: .when(platforms: [.linux])),
            ]
        ),
        .systemLibrary(name: "CSQLite", path: "Sources/CSQLite", pkgConfig: "sqlite3",
                       providers: [.apt(["libsqlite3-dev"]), .brew(["sqlite3"])]),
        .testTarget(
            name: "PolylectTests",
            dependencies: [
                "Polylect",
                .target(name: "CSQLite", condition: .when(platforms: [.linux])),
            ]
        ),
    ]
)
