// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "MaskingLabel",
    platforms: [.iOS(.v15)],
    products: [
        .library(name: "MaskingLabel", targets: ["MaskingLabel"]),
    ],
    targets: [
        .target(name: "MaskingLabel"),
    ]
)
