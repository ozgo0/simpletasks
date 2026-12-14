// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "SimpleTasks",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "SimpleTasksCore", targets: ["SimpleTasksCore"]),
    ],
    targets: [
        // Data model, rules, persistence, undo. No UI. See data-model.md.
        .target(name: "SimpleTasksCore"),
        // The app: floating strip, global shortcut. Run with `swift run SimpleTasks`.
        .executableTarget(name: "SimpleTasks", dependencies: ["SimpleTasksCore"]),
        .testTarget(name: "SimpleTasksCoreTests", dependencies: ["SimpleTasksCore"]),
    ]
)
