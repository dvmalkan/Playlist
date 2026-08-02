// swift-tools-version: 6.0
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "Playlist",
    products: [
        // Products define the executables and libraries a package produces, making them visible to other packages.
        .library(
            name: "Playlist",
            targets: ["Playlist"]),
    ],
    dependencies: [
        .package(name:"SetExpression", path: "../SetExpression"),
        .package(name:"MyUtilLib", path: "../MyUtilLib"),
        .package(url: "https://github.com/apple/swift-atomics.git", .upToNextMajor(from: "1.3.1")),
    ],
    targets: [
        // Targets are the basic building blocks of a package, defining a module or a test suite.
        // Targets can depend on other targets in this package and products from dependencies.
        .target(
            name: "Playlist",
            dependencies: [
                .product(name: "SetExpression", package: "SetExpression"),
                .product(name: "MyUtilLib", package: "MyUtilLib"),
                .product(name: "Atomics", package: "swift-atomics")
            ]
        ),
        .testTarget(
            name: "PlaylistTests",
            dependencies: ["Playlist"]
        ),
    ]
)
