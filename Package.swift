// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "AIFileBar",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "AIFileBar", targets: ["AIFileBarApp"])
    ],
    dependencies: [
        .package(url: "https://github.com/Mijick/CalendarView.git", branch: "main")
    ],
    targets: [
        .executableTarget(
            name: "AIFileBarApp",
            dependencies: [
                .product(name: "MijickCalendarView", package: "CalendarView")
            ],
            path: "Sources/AIFileBarApp",
            resources: [
                .process("Resources")
            ]
        ),
        .testTarget(
            name: "AIFileBarAppTests",
            dependencies: ["AIFileBarApp"],
            path: "Tests/AIFileBarAppTests"
        )
    ]
)
