// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "PadglideKit",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "PadglideCore", targets: ["PadglideCore"]),
        .library(name: "PadglideInput", targets: ["PadglideInput"]),
        .library(name: "PadglideActions", targets: ["PadglideActions"]),
    ],
    targets: [
        // Declarations for Apple's private MultitouchSupport framework.
        .target(
            name: "CMultitouch",
            linkerSettings: [
                .unsafeFlags(["-F/System/Library/PrivateFrameworks"]),
                .linkedFramework("MultitouchSupport"),
            ]
        ),
        .target(name: "PadglideCore"),
        .target(name: "PadglideInput", dependencies: ["PadglideCore", "CMultitouch"]),
        .target(name: "PadglideActions", dependencies: ["PadglideCore"]),
        .testTarget(name: "PadglideCoreTests", dependencies: ["PadglideCore"]),
        .testTarget(name: "PadglideInputTests", dependencies: ["PadglideInput", "CMultitouch"]),
        .testTarget(name: "PadglideActionsTests", dependencies: ["PadglideActions"]),
    ]
)
