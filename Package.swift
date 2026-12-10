// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "Wakeful",
    platforms: [.macOS("14.4")],
    targets: [
        .executableTarget(
            name: "Wakeful",
            path: "Sources/Wakeful",
            linkerSettings: [
                .linkedFramework("CoreAudio"),
                .linkedFramework("CoreMediaIO"),
                .linkedFramework("IOKit"),
                .linkedFramework("ServiceManagement"),
            ]
        ),
        .testTarget(
            name: "WakefulTests",
            dependencies: ["Wakeful"],
            path: "Tests/WakefulTests"
        ),
    ]
)
