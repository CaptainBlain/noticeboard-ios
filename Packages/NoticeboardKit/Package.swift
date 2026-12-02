// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "NoticeboardKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "NoticeboardKit", targets: ["NoticeboardKit"])
    ],
    targets: [
        .target(name: "NoticeboardKit"),
        .testTarget(
            name: "NoticeboardKitTests",
            dependencies: ["NoticeboardKit"],
            resources: [.copy("Fixtures")]
        )
    ]
)
