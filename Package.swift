// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "OnMyDesk",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "OnMyDeskCore"),
        .executableTarget(name: "OnMyDesk", dependencies: ["OnMyDeskCore"]),
        .testTarget(name: "OnMyDeskCoreTests", dependencies: ["OnMyDeskCore"]),
    ],
    swiftLanguageModes: [.v5]
)
