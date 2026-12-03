import SwiftUI

/// A complete on-device chat screen.
///
/// ```swift
/// LLMChatView(model: .auto)
/// ```
///
/// Colors follow the view's `.tint`.
public struct LLMChatView: View {

    @State private var chat: LLMChat
    @State private var draft = ""
    @FocusState private var inputFocused: Bool

    private let placeholder: String

    public init(
        model: ModelChoice = .auto,
        instructions: String? = nil,
        placeholder: String = "Message"
    ) {
        _chat = State(initialValue: LLMChat(model: model, instructions: instructions))
        self.placeholder = placeholder
    }

    /// Use a chat you created, for example to send messages from code.
    public init(chat: LLMChat, placeholder: String = "Message") {
        _chat = State(initialValue: chat)
        self.placeholder = placeholder
    }

    public var body: some View {
        VStack(spacing: 0) {
            content
            if let error = chat.lastError, chat.phase == .ready {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .padding(.horizontal)
                    .padding(.top, 6)
            }
            inputBar
        }
        .task { await chat.load() }
    }

    @ViewBuilder
    private var content: some View {
        switch chat.phase {
        case .ready:
            messageList
        case .failed(let message):
            failureView(message)
        default:
            ModelLoadingView(phase: chat.phase, modelName: chat.modelName)
        }
    }

    private var messageList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 10) {
                    if chat.messages.isEmpty {
                        emptyState
                    }
                    ForEach(chat.messages) { message in
                        MessageBubble(message: message, isStreaming: isStreaming(message))
                            .id(message.id)
                    }
                }
                .padding()
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: chat.messages.last?.text) {
                guard let last = chat.messages.last else { return }
                proxy.scrollTo(last.id, anchor: .bottom)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "lock.shield")
                .font(.largeTitle)
                .foregroundStyle(.tint)
            Text("Ask anything")
                .font(.headline)
            Text("\(chat.modelName) runs on this device. Nothing you type leaves it.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 80)
        .padding(.horizontal, 32)
    }

    private func failureView(_ message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle")
                .font(.largeTitle)
                .foregroundStyle(.orange)
            Text(message)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Button("Try again") {
                Task { await chat.load() }
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var inputBar: some View {
        HStack(alignment: .bottom, spacing: 8) {
            TextField(placeholder, text: $draft, axis: .vertical)
                .lineLimit(1...5)
                .focused($inputFocused)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(.fill.tertiary, in: RoundedRectangle(cornerRadius: 20))
                .onSubmit(send)
                .disabled(chat.phase != .ready)

            if chat.isGenerating {
                Button(action: chat.stop) {
                    Image(systemName: "stop.circle.fill").font(.system(size: 32))
                }
                .accessibilityLabel("Stop")
            } else {
                Button(action: send) {
                    Image(systemName: "arrow.up.circle.fill").font(.system(size: 32))
                }
                .disabled(!canSend)
                .accessibilityLabel("Send")
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(.bar)
    }

    private var canSend: Bool {
        chat.phase == .ready && !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func send() {
        guard canSend, !chat.isGenerating else { return }
        chat.send(draft)
        draft = ""
    }

    private func isStreaming(_ message: ChatMessage) -> Bool {
        chat.isGenerating && message.id == chat.messages.last?.id
    }
}

#Preview("Echo chat") {
    LLMChatView(chat: LLMChat(backend: EchoBackend()))
}
