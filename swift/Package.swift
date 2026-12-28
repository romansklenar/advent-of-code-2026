// swift-tools-version: 6.2
import PackageDescription

// The Darwin overlay links Foundation although nothing here uses it; dropping it makes start-up faster.
let unusedLibraries: [LinkerSetting] = [
    .unsafeFlags(["-Xlinker", "-dead_strip_dylibs"], .when(platforms: [.macOS]))
]

let package = Package(
    name: "AdventOfCode2026",
    platforms: [.macOS(.v15)],
    targets: [
        // Every day plus the shared plumbing in one module, so that the optimiser sees it whole.
        .target(name: "AdventOfCode"),
        .executableTarget(name: "solve", dependencies: ["AdventOfCode"], linkerSettings: unusedLibraries),
        .executableTarget(name: "bench", dependencies: ["AdventOfCode"], linkerSettings: unusedLibraries),
        .testTarget(name: "AdventOfCodeTests", dependencies: ["AdventOfCode"]),
    ]
)
