// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "BudsPop",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "BudsPop", targets: ["BudsPop"])
    ],
    targets: [
        .executableTarget(
            name: "BudsPop",
            path: "Sources/BudsPop",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("IOBluetooth"),
                .linkedFramework("ServiceManagement"),
                .linkedFramework("Carbon")
            ]
        ),
        .testTarget(
            name: "BudsPopTests",
            dependencies: ["BudsPop"],
            path: "Tests/BudsPopTests"
        )
    ]
)
