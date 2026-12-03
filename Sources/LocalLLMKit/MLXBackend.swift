import Foundation
import HuggingFace
import MLX
import MLXHuggingFace
import MLXLLM
import MLXLMCommon
import Tokenizers

#if canImport(UIKit)
import UIKit
#endif

/// Runs an open model from Hugging Face on the GPU with MLX.
///
/// Weights are downloaded once and cached on disk. The first `load` can take a
/// while on cellular, so show `LoadPhase.downloading` progress to the user.
@MainActor
public final class MLXBackend: LLMBackend {

    public let kind = BackendKind.mlx
    public let model: ModelSpec
    public var displayName: String { model.displayName }

    /// Generation settings. Change before `load()`.
    public var generateParameters: GenerateParameters

    private let instructions: String?
    private var container: ModelContainer?
    private var session: ChatSession?
    // Only touched on the main actor and in deinit, after the last reference is gone.
    nonisolated(unsafe) private var memoryWarningObserver: NSObjectProtocol?

    public init(
        model: ModelSpec,
        instructions: String? = nil,
        temperature: Float = 0.6,
        maxTokens: Int = 1024
    ) {
        self.model = model
        self.instructions = instructions
        self.generateParameters = GenerateParameters(maxTokens: maxTokens, temperature: temperature)
    }

    deinit {
        if let memoryWarningObserver {
            NotificationCenter.default.removeObserver(memoryWarningObserver)
        }
    }

    public func load(progress: @escaping @Sendable (LoadPhase) -> Void) async throws {
        if DeviceProbe.isSimulator {
            throw LocalLLMError.simulatorNotSupported
        }
        if session != nil {
            progress(.ready)
            return
        }

        // MLX keeps freed GPU buffers around for reuse. On a phone that cache
        // competes with the model for the same memory budget, so keep it small.
        MLX.Memory.cacheLimit = 32 * 1024 * 1024
        observeMemoryWarnings()

        let container = try await #huggingFaceLoadModelContainer(
            configuration: ModelConfiguration(id: model.id),
            progress: LoadProgressHandlers(
                download: { progress(.downloading($0.fractionCompleted)) },
                weights: { progress(.loadingWeights($0.fractionCompleted)) }
            )
        )

        self.container = container
        session = makeSession(container)
        progress(.ready)
    }

    public func stream(_ prompt: String) -> AsyncThrowingStream<String, Error> {
        guard let session else {
            return AsyncThrowingStream { $0.finish(throwing: LocalLLMError.notLoaded) }
        }
        return session.streamResponse(to: prompt)
    }

    public func reset() async {
        // A fresh session drops the history. The loaded model is kept.
        if let container {
            session = makeSession(container)
        }
    }

    /// Drop the model from memory. The next `load` reads it from disk again.
    public func unload() {
        session = nil
        container = nil
        MLX.Memory.clearCache()
    }

    private func makeSession(_ container: ModelContainer) -> ChatSession {
        ChatSession(
            container,
            instructions: instructions,
            generateParameters: generateParameters
        )
    }

    private func observeMemoryWarnings() {
        #if canImport(UIKit) && !os(watchOS)
        guard memoryWarningObserver == nil else { return }
        memoryWarningObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil,
            queue: .main
        ) { _ in
            MLX.Memory.clearCache()
        }
        #endif
    }
}
