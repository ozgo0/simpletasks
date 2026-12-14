// swift-tools-version:5.10
// Step 0 spike: proves the floating strip window behaves as specified.
// Throwaway code. See ../roadmap.md, Step 0.
import PackageDescription

let package = Package(
    name: "StripSpike",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "StripSpike", path: "Sources")
    ]
)
