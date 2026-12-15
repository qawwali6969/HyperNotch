// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "HyperNotch",
    platforms: [
        .macOS(.v14)
    ],
    targets: [
        .target(name: "HyperNotchCore"),
        .testTarget(name: "HyperNotchCoreTests", dependencies: ["HyperNotchCore"])
    ]
)

// Run the same Foundation-only policy and file tests in non-AppKit environments.
#if os(macOS)
package.products.append(.executable(name: "HyperNotch", targets: ["HyperNotch"]))
package.targets.append(contentsOf: [
    .executableTarget(name: "HyperNotch", dependencies: ["HyperNotchCore"]),
    .testTarget(name: "HyperNotchTests", dependencies: ["HyperNotch", "HyperNotchCore"]),
    .testTarget(name: "HyperNotchUITests", dependencies: ["HyperNotch"])
])
#endif
