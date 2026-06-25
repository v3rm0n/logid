// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "logid",
    platforms: [.macOS(.v11)],
    targets: [
        .executableTarget(
            name: "logid",
            path: "Sources/logid"
        )
    ]
)
