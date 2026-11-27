// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Owly",
    platforms: [.macOS(.v13)],
    dependencies: [
        .package(url: "https://github.com/getsentry/sentry-cocoa", from: "9.36.0"),
    ],
    targets: [
        .executableTarget(
            name: "Owly",
            dependencies: [.product(name: "SentrySPM", package: "sentry-cocoa")]
        ),
    ]
)
