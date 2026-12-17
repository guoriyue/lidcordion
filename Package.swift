// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Lidcordion",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "Lidcordion", path: "Sources/Lidcordion", resources: [.copy("Samples")])
    ]
)
