// swift-tools-version: 6.2
import PackageDescription

let package = Package(
  name: "jericho",
  platforms: [.macOS("14.4")],
  dependencies: [
    .package(url: "https://github.com/apple/swift-argument-parser", from: "1.5.0")
  ],
  targets: [
    .target(name: "JerichoCore"),
    .executableTarget(
      name: "jericho",
      dependencies: [
        "JerichoCore", .product(name: "ArgumentParser", package: "swift-argument-parser"),
      ]),
    .target(name: "JerichoUI", dependencies: ["JerichoCore"]),
    .executableTarget(name: "JerichoApp", dependencies: ["JerichoUI"]),
    .testTarget(name: "JerichoCoreTests", dependencies: ["JerichoCore"]),
    .testTarget(name: "JerichoUITests", dependencies: ["JerichoUI"]),
    .testTarget(name: "CommandTests", dependencies: ["jericho", "JerichoCore"]),
  ]
)

for target in package.targets {
  target.swiftSettings = [.treatAllWarnings(as: .error)]
}
