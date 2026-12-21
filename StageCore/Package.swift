// swift-tools-version:5.9
// StageCore: Staged's reel engine. It is generic: no story content lives here.
// A host registers its own content through the registries in Registries.swift.
import PackageDescription

let package = Package(
    name: "StageCore",
    platforms: [.macOS("27.0")],
    products: [.library(name: "StageCore", targets: ["StageCore"])],
    targets: [
        .target(name: "StageCore", resources: [.copy("Recipes"), .copy("Fonts")]),   // the bundled recipes (recipe/1); the text face (D-0049)
        .executableTarget(name: "StageRender", dependencies: ["StageCore"]),   // the parity tool: renders with no host
        .testTarget(name: "StageCoreTests", dependencies: ["StageCore"]),
    ]
)
