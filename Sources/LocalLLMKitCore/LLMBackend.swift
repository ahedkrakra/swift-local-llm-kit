import Foundation

/// One message in a conversation.
public struct ChatMessage: Identifiable, Sendable, Hashable, Codable {
    public enum Role: String, Sendable, Codable {
        case user, assistant
    }

    public let id: UUID
    public let role: Role
    public var text: String
    public let createdAt: Date

    public init(id: UUID = UUID(), role: Role, text: String, createdAt: Date = Date()) {
        self.id = id
        self.role = role
        self.text = text
        self.createdAt = createdAt
    }
}

/// Where a backend is in getting ready.
public enum LoadPhase: Sendable, Equatable {
    case idle
    /// Downloading weights. Value is 0...1.
    case downloading(Double)
    /// Reading weights from disk into memory. Value is 0...1.
    case loadingWeights(Double)
    case ready
    case failed(String)
}

public enum BackendKind: String, Sendable, Codable {
    /// Apple's built-in on-device model (iOS 26+ with Apple Intelligence on).
    case appleFoundation
    /// An open model downloaded from Hugging Face and run with MLX.
    case mlx
    /// Anything else, such as `EchoBackend` or your own.
    case custom
}

/// Something that can answer prompts. The kit ships an MLX backend, an Apple
/// Foundation Models backend and `EchoBackend`. Conform to this to plug in your own.
@MainActor
public protocol LLMBackend: AnyObject {
    var kind: BackendKind { get }
    var displayName: String { get }

    /// Download and load the model. Safe to call more than once.
    /// `progress` may be called from any thread.
    func load(progress: @escaping @Sendable (LoadPhase) -> Void) async throws

    /// Send a user message and stream back the reply as text pieces (deltas).
    /// The backend keeps the conversation history.
    func stream(_ prompt: String) -> AsyncThrowingStream<String, Error>

    /// Forget the conversation history.
    func reset() async
}

/// A fake backend that repeats your message back word by word.
/// Use it for SwiftUI previews, the Simulator and UI tests.
@MainActor
public final class EchoBackend: LLMBackend {
    public let kind = BackendKind.custom
    public let displayName = "Echo (preview)"
    private let delay: Duration

    public init(delay: Duration = .milliseconds(40)) {
        self.delay = delay
    }

    public func load(progress: @escaping @Sendable (LoadPhase) -> Void) async throws {
        for step in stride(from: 0.0, through: 1.0, by: 0.25) {
            progress(.downloading(step))
            try await Task.sleep(for: delay)
        }
        progress(.ready)
    }

    public func stream(_ prompt: String) -> AsyncThrowingStream<String, Error> {
        let (stream, continuation) = AsyncThrowingStream<String, Error>.makeStream()
        let words = ("You said: " + prompt).split(separator: " ").map(String.init)
        let delay = self.delay
        let task = Task {
            for (index, word) in words.enumerated() {
                if Task.isCancelled { break }
                continuation.yield(index == 0 ? word : " " + word)
                try? await Task.sleep(for: delay)
            }
            continuation.finish()
        }
        continuation.onTermination = { _ in task.cancel() }
        return stream
    }

    public func reset() async {}
}
