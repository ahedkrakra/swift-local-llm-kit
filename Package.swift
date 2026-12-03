// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "LocalLLMKit",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
        .visionOS(.v1),
    ],
    products: [
        // Everything: backends + SwiftUI views. Most apps want this one.
        .library(name: "LocalLLMKit", targets: ["LocalLLMKit"]),
        // Just the device-fit math and model catalog. No MLX, no UI. Builds on Linux too.
        .library(name: "LocalLLMKitCore", targets: ["LocalLLMKitCore"]),
    ],
    dependencies: [
        .package(url: "https://github.com/ml-explore/mlx-swift", .upToNextMinor(from: "0.33.0")),
        .package(url: "https://github.com/ml-explore/mlx-swift-lm", .upToNextMinor(from: "3.33.0")),
        .package(url: "https://github.com/huggingface/swift-huggingface", from: "0.9.0"),
        .package(url: "https://github.com/huggingface/swift-transformers", from: "1.3.0"),
    ],
    targets: [
        .target(
            name: "LocalLLMKitCore",
            path: "Sources/LocalLLMKitCore"
        ),
        .target(
            name: "LocalLLMKit",
            dependencies: [
                "LocalLLMKitCore",
                .product(name: "MLX", package: "mlx-swift"),
                .product(name: "MLXLLM", package: "mlx-swift-lm"),
                .product(name: "MLXLMCommon", package: "mlx-swift-lm"),
                .product(name: "MLXHuggingFace", package: "mlx-swift-lm"),
                .product(name: "HuggingFace", package: "swift-huggingface"),
                .product(name: "Tokenizers", package: "swift-transformers"),
            ],
            path: "Sources/LocalLLMKit"
        ),
        .testTarget(
            name: "LocalLLMKitCoreTests",
            dependencies: ["LocalLLMKitCore"],
            path: "Tests/LocalLLMKitCoreTests"
        ),
    ]
)
