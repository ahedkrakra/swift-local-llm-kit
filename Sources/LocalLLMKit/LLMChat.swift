import Foundation
import Observation

/// The state behind a chat screen: messages, loading progress and streaming.
///
/// `LLMChatView` creates one for you. Create your own when you want to build a
/// custom UI, or to send messages from code.
@MainActor
@Observable
public final class LLMChat {

    public private(set) var messages: [ChatMessage] = []
    public private(set) var phase: LoadPhase = .idle
    public private(set) var isGenerating = false
    /// Name of the model in use, e.g. "Qwen3 4B". Empty until a backend is chosen.
    public private(set) var modelName = ""
    /// The last error, for showing a banner. Cleared on the next send.
    public var lastError: String?

    private let choice: ModelChoice?
    private let instructions: String?
    private let selector: ModelSelector
    private var backend: (any LLMBackend)?
    private var generationTask: Task<Void, Never>?
    private var activeReplyID: UUID?

    /// Chat with a model picked by `choice`.
    public init(
        model choice: ModelChoice = .auto,
        instructions: String? = nil,
        selector: ModelSelector = ModelSelector()
    ) {
        self.choice = choice
        self.instructions = instructions
        self.selector = selector
    }

    /// Chat with a backend you built yourself (or `EchoBackend` for previews).
    public init(backend: any LLMBackend) {
        self.choice = nil
        self.instructions = nil
        self.selector = ModelSelector()
        self.backend = backend
        self.modelName = backend.displayName
    }

    /// Pick the backend, download the model if needed and load it.
    /// Safe to call again after a failure to retry.
    public func load() async {
        if phase == .ready { return }
        lastError = nil
        do {
            let backend = try resolveBackend()
            phase = .downloading(0)
            try await backend.load { [weak self] newPhase in
                Task { @MainActor in self?.applyProgress(newPhase) }
            }
            phase = .ready
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    /// Send a message and stream the reply into `messages`.
    public func send(_ text: String) {
        let prompt = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty, !isGenerating, phase == .ready, let backend else { return }

        lastError = nil
        messages.append(ChatMessage(role: .user, text: prompt))
        let reply = ChatMessage(role: .assistant, text: "")
        messages.append(reply)
        isGenerating = true
        activeReplyID = reply.id

        generationTask = Task { [weak self] in
            do {
                for try await piece in backend.stream(prompt) {
                    guard let self else { return }
                    self.append(piece, to: reply.id)
                }
            } catch is CancellationError {
                // Stopped by the user. Keep whatever was generated.
            } catch {
                self?.lastError = error.localizedDescription
            }
            self?.finishGeneration(replyID: reply.id)
        }
    }

    /// Stop the reply that is being generated.
    public func stop() {
        generationTask?.cancel()
        generationTask = nil
        activeReplyID = nil
        isGenerating = false
    }

    /// Clear the conversation and the model's memory of it.
    public func reset() async {
        stop()
        messages.removeAll()
        await backend?.reset()
    }

    // MARK: - Private

    private func resolveBackend() throws -> any LLMBackend {
        if let backend { return backend }
        let made = try LocalLLM.makeBackend(
            for: choice ?? .auto, instructions: instructions, selector: selector)
        backend = made
        modelName = made.displayName
        return made
    }

    private func applyProgress(_ newPhase: LoadPhase) {
        // Progress callbacks hop threads and can arrive late. Never go backwards from ready.
        guard phase != .ready else { return }
        if case .ready = newPhase { return }  // load() sets .ready itself once loading returns
        phase = newPhase
    }

    private func append(_ piece: String, to id: UUID) {
        guard let index = messages.firstIndex(where: { $0.id == id }) else { return }
        messages[index].text += piece
    }

    private func finishGeneration(replyID: UUID) {
        // Drop an empty reply bubble if nothing came back.
        if let index = messages.firstIndex(where: { $0.id == replyID }),
            messages[index].text.isEmpty
        {
            messages.remove(at: index)
        }
        // A stopped reply can finish after a new one started. Only the active one resets state.
        guard activeReplyID == replyID else { return }
        activeReplyID = nil
        isGenerating = false
        generationTask = nil
    }
}
