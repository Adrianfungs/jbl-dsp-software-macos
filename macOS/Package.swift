// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "JBLDSPSoftware",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "JBLDSPSoftware", targets: ["JBLDSPSoftware"])
    ],
    targets: [
        .executableTarget(
            name: "JBLDSPSoftware",
            resources: [
                .process("Resources")
            ]
        )
    ]
)
