// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "BestMoments",
    platforms: [.macOS(.v15)],
    products: [.executable(name: "BestMoments", targets: ["BestMomentsApp"])],
    targets: [
        .target(name: "MomentsCore"),
        .executableTarget(name: "BestMomentsApp", dependencies: ["MomentsCore"]),
        .testTarget(name: "MomentsCoreTests", dependencies: ["MomentsCore"]),
        .testTarget(name: "BestMomentsAppTests", dependencies: ["BestMomentsApp", "MomentsCore"]),
    ],
    swiftLanguageModes: [.v5]
)
