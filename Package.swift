// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "simulator-re",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "StatusBarBatteryKit",
            targets: ["StatusBarBatteryKit"]
        ),
        .executable(
            name: "BatteryLabApp",
            targets: ["BatteryLabApp"]
        ),
        .executable(
            name: "simre",
            targets: ["simre"]
        )
    ],
    targets: [
        .target(
            name: "StatusBarBatteryKit"
        ),
        .executableTarget(
            name: "BatteryLabApp",
            dependencies: ["StatusBarBatteryKit"]
        ),
        .executableTarget(
            name: "simre",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "StatusBarBatteryKitTests",
            dependencies: ["StatusBarBatteryKit"]
        )
    ]
)
