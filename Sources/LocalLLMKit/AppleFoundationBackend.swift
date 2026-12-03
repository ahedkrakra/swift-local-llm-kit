#if canImport(FoundationModels)
import Foundation
import FoundationModels

/// Apple's built-in on-device model (Apple Intelligence).
/// Nothing to download, but it needs iOS 26 / macOS 26, a supported device,
/// and Apple Intelligence turned on in Settings.
@available(iOS 26.0, macOS 26.0, visionOS 26.0, *)
@MainActor
public final class AppleFoundationBackend: LLMBackend {

    public let kind = BackendKind.appleFoundation
    public let displayName = "Apple Intelligence"

    private let instructions: String?
    private var session: LanguageModelSession?

    public init(instructions: String? = nil) {
        self.instructions = instructions
    }

    public nonisolated static var isAvailable: Bool {
        if case .available = SystemLanguageModel.default.availability { return true }
        return false
    }

    /// Why the model cannot be used, or nil if it can.
    public nonisolated static var unavailableReason: String? {
        switch SystemLanguageModel.default.availability {
        case .available:
            return nil
        case .unavailable(let reason):
            return String(describing: reason)
        }
    }

    public func load(progress: @escaping @Sendable (LoadPhase) -> Void) async throws {
        if let reason = Self.unavailableReason {
            throw LocalLLMError.appleIntelligenceUnavailable(reason)
        }
        if session == nil {
            let newSession = makeSession()
            newSession.prewarm()
            session = newSession
        }
        progress(.ready)
    }

    public func stream(_ prompt: String) -> AsyncThrowingStream<String, Error> {
        let (stream, continuation) = AsyncThrowingStream<String, Error>.makeStream()
        guard let session else {
            continuation.finish(throwing: LocalLLMError.notLoaded)
            return stream
        }
        guard !session.isResponding else {
            continuation.finish(throwing: LocalLLMError.alreadyGenerating)
            return stream
        }

        let task = Task {
            do {
                // Apple streams growing snapshots of the full reply.
                // Turn them into deltas so every backend behaves the same.
                var sent = ""
                for try await snapshot in session.streamResponse(to: prompt) {
                    let full = snapshot.content
                    if full.hasPrefix(sent) {
                        let delta = String(full.dropFirst(sent.count))
                        if !delta.isEmpty { continuation.yield(delta) }
                    }
                    sent = full
                }
                continuation.finish()
            } catch {
                continuation.finish(throwing: error)
            }
        }
        continuation.onTermination = { _ in task.cancel() }
        return stream
    }

    public func reset() async {
        session = makeSession()
    }

    private func makeSession() -> LanguageModelSession {
        if let instructions {
            return LanguageModelSession(instructions: instructions)
        }
        return LanguageModelSession()
    }
}
#endif
