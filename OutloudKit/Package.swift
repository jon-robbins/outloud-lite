// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "OutloudKit",
    defaultLocalization: "en",
    platforms: [
        .iOS("27.0"),
        .macOS("26.0"),
    ],
    products: [
        .library(name: "OutloudKit", targets: ["OutloudKit"]),
        .library(name: "OutloudUI", targets: ["OutloudUI"]),
        .library(name: "OutloudMLX", targets: ["OutloudMLX"]),
    ],
    dependencies: [
        // Parakeet v3 (ADR 0006). The text-normalisation trait would add a prebuilt binary
        // Outloud does not use.
        .package(
            url: "https://github.com/FluidInference/FluidAudio.git", exact: "0.17.7", traits: []),
        .package(url: "https://github.com/argmaxinc/argmax-oss-swift.git", exact: "1.1.1"),
        // The local cleanup models of the Mac (ADR 0043). The trait would add an adapter for
        // Foundation Models that needs macOS 27 and that Outloud does not use.
        .package(
            url: "https://github.com/ml-explore/mlx-swift-lm.git", exact: "3.33.0", traits: []),
        .package(url: "https://github.com/huggingface/swift-transformers.git", exact: "1.4.0"),
    ],
    targets: [
        .target(
            name: "OutloudKit",
            dependencies: [
                .product(name: "FluidAudio", package: "FluidAudio"),
                .product(name: "WhisperKit", package: "argmax-oss-swift"),
            ],
            resources: [.process("Resources")]),
        .target(
            name: "OutloudUI", dependencies: ["OutloudKit"], resources: [.process("Resources")]),
        .target(
            name: "OutloudMLX",
            dependencies: [
                "OutloudKit",
                .product(name: "MLXLLM", package: "mlx-swift-lm"),
                .product(name: "MLXLMCommon", package: "mlx-swift-lm"),
                .product(name: "MLXHuggingFace", package: "mlx-swift-lm"),
                .product(name: "Tokenizers", package: "swift-transformers"),
            ]),
        .testTarget(name: "OutloudKitTests", dependencies: ["OutloudKit"]),
        .executableTarget(
            name: "OutloudCleanupBenchmark", dependencies: ["OutloudKit", "OutloudMLX"],
            path: "Tools/CleanupBenchmark"),
        .executableTarget(
            name: "OutloudBenchmark", dependencies: ["OutloudKit"], path: "Tools/Benchmark"),
    ]
)
