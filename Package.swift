// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "sanguo-eiketsuden-launcher",
    platforms: [.macOS(.v13)],
    products: [
        .executable(
            name: "SanguoEiketsudenLauncher",
            targets: ["SanguoEiketsudenLauncher"]
        ),
    ],
    targets: [
        .executableTarget(
            name: "SanguoEiketsudenLauncher",
            path: "Sources/SanguoEiketsudenLauncher"
        ),
        .testTarget(
            name: "SanguoEiketsudenLauncherTests",
            dependencies: ["SanguoEiketsudenLauncher"],
            path: "Tests/SanguoEiketsudenLauncherTests"
        ),
    ]
)
