// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SeestarManager",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "SeestarManager",
            path: "Sources/SeestarManager"
        )
    ]
)
