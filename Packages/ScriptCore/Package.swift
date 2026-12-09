// swift-tools-version:5.9
import PackageDescription

// ScriptCore holds everything about screenplays that doesn't need a screen:
// parsing Fountain / Final Draft, page layout, scenes, characters, search, table-read parts, export.
// It has no UIKit/SwiftUI dependency, so its tests run anywhere Swift runs.
let package = Package(
    name: "ScriptCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "ScriptCore", targets: ["ScriptCore"])],
    targets: [
        .target(name: "ScriptCore"),
        .testTarget(name: "ScriptCoreTests", dependencies: ["ScriptCore"]),
    ]
)
