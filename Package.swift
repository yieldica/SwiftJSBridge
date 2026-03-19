// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "SwiftJSBridge",
    platforms: [.iOS(.v15), .macOS(.v14)],
    products: [
        .library(name: "SwiftJSBridge", targets: ["SwiftJSBridge"]),
    ],
    targets: [
        .target(
            name: "SwiftJSBridge",
            resources: [.process("Assets")]
        ),
        .testTarget(
            name: "SwiftJSBridgeTests",
            dependencies: ["SwiftJSBridge"]
        ),
    ]
)
