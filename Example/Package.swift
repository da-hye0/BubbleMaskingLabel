// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "MaskingLabelExample",
    platforms: [.iOS(.v15)],
    dependencies: [
        .package(name: "MaskingLabel", path: "../"),
    ],
    targets: [
        .executableTarget(
            name: "MaskingLabelExample",
            dependencies: ["MaskingLabel"],
            path: "MaskingLabelExample"
        ),
    ]
)
