// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Pano",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "Pano",
            path: "Sources/Pano"
        )
    ]
)
