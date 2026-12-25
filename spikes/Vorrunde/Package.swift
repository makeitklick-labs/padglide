// swift-tools-version:5.9
import PackageDescription

// Wegwerf-Programm für die Vorversuche aus docs/specs/2026-12-24-padglide-design.md.
// Nicht Teil der App.
let package = Package(
    name: "Vorrunde",
    platforms: [.macOS(.v14)],
    targets: [
        .target(
            name: "CMultitouch",
            linkerSettings: [
                .unsafeFlags(["-F/System/Library/PrivateFrameworks"]),
                .linkedFramework("MultitouchSupport"),
            ]
        ),
        .executableTarget(name: "Vorrunde", dependencies: ["CMultitouch"]),
    ]
)
