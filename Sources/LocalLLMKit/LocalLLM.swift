import Foundation
@_exported import LocalLLMKitCore

/// Which model a chat should use.
public enum ModelChoice: Sendable {
    /// Apple's built-in model when it is available (no download), otherwise the
    /// best MLX model this device can run. The right default for most apps.
    case auto
    /// Always pick an MLX model for this device, even if Apple's model is available.
    case autoMLX
    /// Apple's built-in model only. Fails if Apple Intelligence is off or unsupported.
    case appleFoundation
    /// A specific MLX model.
    case mlx(ModelSpec)
}

public enum LocalLLMError: Error, LocalizedError, Equatable {
    case simulatorNotSupported
    case appleIntelligenceUnavailable(String)
    case notLoaded
    case alreadyGenerating

    public var errorDescription: String? {
        switch self {
        case .simulatorNotSupported:
            return "MLX models need a real device. The Simulator has no supported Metal GPU. Use EchoBackend for previews."
        case .appleIntelligenceUnavailable(let reason):
            return "Apple's on-device model is unavailable: \(reason)."
        case .notLoaded:
            return "The model is not loaded yet. Call load() first."
        case .alreadyGenerating:
            return "A reply is already being generated."
        }
    }
}

/// Entry point for everything that is not a view.
public enum LocalLLM {

    /// The device this app is running on.
    public static var currentDevice: DeviceProfile { DeviceProbe.current() }

    /// True when Apple's built-in model can be used right now.
    public static var isAppleModelAvailable: Bool {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, visionOS 26.0, *) {
            return AppleFoundationBackend.isAvailable
        }
        #endif
        return false
    }

    /// Fit reports for the whole catalog on this device. Handy for a
    /// "which models can I run?" screen. See `LLMDeviceReportView`.
    public static func fitReports(selector: ModelSelector = ModelSelector()) -> [FitReport] {
        selector.reports(for: currentDevice)
    }

    /// Build the backend for a choice. Nothing is downloaded until `load` is called.
    @MainActor
    public static func makeBackend(
        for choice: ModelChoice,
        instructions: String? = nil,
        selector: ModelSelector = ModelSelector()
    ) throws -> any LLMBackend {
        switch choice {
        case .auto:
            if let apple = makeAppleBackend(instructions: instructions) {
                return apple
            }
            return MLXBackend(model: try selector.bestModel(for: currentDevice), instructions: instructions)

        case .autoMLX:
            return MLXBackend(model: try selector.bestModel(for: currentDevice), instructions: instructions)

        case .appleFoundation:
            if let apple = makeAppleBackend(instructions: instructions) {
                return apple
            }
            throw LocalLLMError.appleIntelligenceUnavailable(appleUnavailableReason)

        case .mlx(let model):
            return MLXBackend(model: model, instructions: instructions)
        }
    }

    @MainActor
    private static func makeAppleBackend(instructions: String?) -> (any LLMBackend)? {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, visionOS 26.0, *), AppleFoundationBackend.isAvailable {
            return AppleFoundationBackend(instructions: instructions)
        }
        #endif
        return nil
    }

    private static var appleUnavailableReason: String {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, visionOS 26.0, *) {
            return AppleFoundationBackend.unavailableReason ?? "unknown reason"
        }
        #endif
        return "requires iOS 26 or macOS 26"
    }
}
