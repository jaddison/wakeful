// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "StayAwake",
    platforms: [.macOS("14.4")],
    targets: [
        .executableTarget(
            name: "StayAwake",
            path: "Sources/StayAwake",
            linkerSettings: [
                .linkedFramework("CoreAudio"),
                .linkedFramework("CoreMediaIO"),
                .linkedFramework("IOKit"),
                .linkedFramework("ServiceManagement"),
            ]
        ),
        .testTarget(
            name: "StayAwakeTests",
            dependencies: ["StayAwake"],
            path: "Tests/StayAwakeTests"
        ),
    ]
)
