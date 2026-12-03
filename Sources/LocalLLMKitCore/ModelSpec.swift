import Foundation

/// A model the kit can download and run with MLX.
///
/// The architecture numbers (`layers`, `kvHeads`, `headDim`) are only used to
/// estimate how much memory the conversation history (the KV cache) will take.
public struct ModelSpec: Sendable, Hashable, Codable, Identifiable {

    /// Hugging Face repository, for example `mlx-community/Qwen3-4B-4bit`.
    public var id: String

    /// Name shown in the UI.
    public var displayName: String

    /// Total parameters, in billions (embeddings included).
    public var parameterCountBillions: Double

    /// Effective bits per weight on disk. MLX 4-bit with group size 64 stores a
    /// 16-bit scale and bias per 64 weights, so it is 4 + 32/64 = 4.5.
    public var bitsPerWeight: Double

    public var layers: Int
    public var kvHeads: Int
    public var headDim: Int

    /// Higher means better answers. Used to rank models that fit.
    public var qualityTier: Int

    /// License of the model weights. Show this to your users if you ship the model.
    public var license: String

    public init(
        id: String,
        displayName: String,
        parameterCountBillions: Double,
        bitsPerWeight: Double = 4.5,
        layers: Int,
        kvHeads: Int,
        headDim: Int,
        qualityTier: Int,
        license: String
    ) {
        self.id = id
        self.displayName = displayName
        self.parameterCountBillions = parameterCountBillions
        self.bitsPerWeight = bitsPerWeight
        self.layers = layers
        self.kvHeads = kvHeads
        self.headDim = headDim
        self.qualityTier = qualityTier
        self.license = license
    }

    /// Size of the weights in memory: parameters × bits ÷ 8.
    public var weightBytes: UInt64 {
        UInt64(parameterCountBillions * 1_000_000_000 * bitsPerWeight / 8)
    }

    /// KV cache size for a given context length, stored as 16-bit floats:
    /// 2 (key + value) × layers × kvHeads × headDim × 2 bytes × tokens.
    public func kvCacheBytes(contextTokens: Int) -> UInt64 {
        let perToken = 2 * layers * kvHeads * headDim * 2
        return UInt64(perToken) * UInt64(max(contextTokens, 0))
    }
}

extension ModelSpec {
    public static let qwen3_0_6B = ModelSpec(
        id: "mlx-community/Qwen3-0.6B-4bit", displayName: "Qwen3 0.6B",
        parameterCountBillions: 0.75, layers: 28, kvHeads: 8, headDim: 128,
        qualityTier: 1, license: "Apache-2.0")

    public static let gemma3_1B = ModelSpec(
        id: "mlx-community/gemma-3-1b-it-qat-4bit", displayName: "Gemma 3 1B",
        parameterCountBillions: 1.0, layers: 26, kvHeads: 1, headDim: 256,
        qualityTier: 2, license: "Gemma Terms of Use")

    public static let llama3_2_1B = ModelSpec(
        id: "mlx-community/Llama-3.2-1B-Instruct-4bit", displayName: "Llama 3.2 1B",
        parameterCountBillions: 1.24, layers: 16, kvHeads: 8, headDim: 64,
        qualityTier: 2, license: "Llama 3.2 Community License")

    public static let qwen3_1_7B = ModelSpec(
        id: "mlx-community/Qwen3-1.7B-4bit", displayName: "Qwen3 1.7B",
        parameterCountBillions: 2.0, layers: 28, kvHeads: 8, headDim: 128,
        qualityTier: 3, license: "Apache-2.0")

    public static let llama3_2_3B = ModelSpec(
        id: "mlx-community/Llama-3.2-3B-Instruct-4bit", displayName: "Llama 3.2 3B",
        parameterCountBillions: 3.21, layers: 28, kvHeads: 8, headDim: 128,
        qualityTier: 4, license: "Llama 3.2 Community License")

    public static let qwen3_4B = ModelSpec(
        id: "mlx-community/Qwen3-4B-4bit", displayName: "Qwen3 4B",
        parameterCountBillions: 4.0, layers: 36, kvHeads: 8, headDim: 128,
        qualityTier: 5, license: "Apache-2.0")

    public static let qwen3_8B = ModelSpec(
        id: "mlx-community/Qwen3-8B-4bit", displayName: "Qwen3 8B",
        parameterCountBillions: 8.2, layers: 36, kvHeads: 8, headDim: 128,
        qualityTier: 6, license: "Apache-2.0")

    /// The built-in catalog, smallest first. Pass your own array to
    /// `ModelSelector(catalog:)` to use different models.
    public static let defaultCatalog: [ModelSpec] = [
        .qwen3_0_6B, .gemma3_1B, .llama3_2_1B, .qwen3_1_7B, .llama3_2_3B, .qwen3_4B, .qwen3_8B,
    ]
}
