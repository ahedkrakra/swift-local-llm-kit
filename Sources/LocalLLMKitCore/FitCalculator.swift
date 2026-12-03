import Foundation

/// The result of checking one model against one device.
public struct FitReport: Sendable, Equatable, Identifiable {
    public var id: String { model.id }

    public let model: ModelSpec
    public let weightsBytes: UInt64
    public let kvCacheBytes: UInt64
    public let overheadBytes: UInt64
    /// weights + KV cache + runtime overhead
    public let requiredBytes: UInt64
    /// The part of the app's memory budget we allow ourselves to use.
    public let usableBudgetBytes: UInt64
    /// Rough generation speed. Treat it as "about this fast", not a benchmark.
    public let estimatedTokensPerSecond: Double

    public var fits: Bool { requiredBytes <= usableBudgetBytes }

    /// Share of the usable budget left after loading. Negative when it does not fit.
    public var headroom: Double {
        guard usableBudgetBytes > 0 else { return -1 }
        return 1 - Double(requiredBytes) / Double(usableBudgetBytes)
    }
}

/// Works out whether a model fits in memory and roughly how fast it will run.
///
/// Memory needed = weights + KV cache + runtime overhead.
/// It fits when that is at most `safetyMargin` × the app's memory budget.
///
/// Speed: generating each token reads every weight once, so
/// tokens/s ≈ bandwidth × efficiency ÷ bytes read per token.
public struct FitCalculator: Sendable, Equatable {

    /// Context length to reserve KV cache for.
    public var contextTokens: Int
    /// Memory for the MLX runtime, Metal buffers and activations.
    public var runtimeOverheadBytes: UInt64
    /// Use at most this share of the budget. The rest absorbs estimation errors
    /// and the app's own memory use.
    public var safetyMargin: Double
    /// Share of peak memory bandwidth that generation actually achieves.
    public var bandwidthEfficiency: Double

    public init(
        contextTokens: Int = 4096,
        runtimeOverheadBytes: UInt64 = 400 * .megabyte,
        safetyMargin: Double = 0.85,
        bandwidthEfficiency: Double = 0.6
    ) {
        self.contextTokens = contextTokens
        self.runtimeOverheadBytes = runtimeOverheadBytes
        self.safetyMargin = safetyMargin
        self.bandwidthEfficiency = bandwidthEfficiency
    }

    public func report(for model: ModelSpec, on device: DeviceProfile) -> FitReport {
        let weights = model.weightBytes
        let kv = model.kvCacheBytes(contextTokens: contextTokens)
        let required = weights + kv + runtimeOverheadBytes
        let usable = UInt64(Double(device.appMemoryBudgetBytes) * safetyMargin)

        // Assume the cache is about half full on average during a chat.
        let bytesPerToken = Double(weights) + Double(kv) / 2
        let tokensPerSecond =
            bytesPerToken > 0
            ? device.memoryBandwidthGBps * 1_000_000_000 * bandwidthEfficiency / bytesPerToken
            : 0

        return FitReport(
            model: model,
            weightsBytes: weights,
            kvCacheBytes: kv,
            overheadBytes: runtimeOverheadBytes,
            requiredBytes: required,
            usableBudgetBytes: usable,
            estimatedTokensPerSecond: tokensPerSecond
        )
    }
}
