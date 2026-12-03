import SwiftUI

/// One chat bubble. Assistant text is rendered as inline Markdown.
public struct MessageBubble: View {

    public let message: ChatMessage
    public var isStreaming: Bool

    public init(message: ChatMessage, isStreaming: Bool = false) {
        self.message = message
        self.isStreaming = isStreaming
    }

    private var isUser: Bool { message.role == .user }

    public var body: some View {
        HStack {
            if isUser { Spacer(minLength: 48) }
            Group {
                if message.text.isEmpty && isStreaming {
                    TypingIndicator()
                } else {
                    Text(rendered)
                        .textSelection(.enabled)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .foregroundStyle(isUser ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
            .background(
                isUser ? AnyShapeStyle(.tint) : AnyShapeStyle(.fill.secondary),
                in: RoundedRectangle(cornerRadius: 18, style: .continuous)
            )
            if !isUser { Spacer(minLength: 48) }
        }
    }

    private var rendered: AttributedString {
        let options = AttributedString.MarkdownParsingOptions(
            interpretedSyntax: .inlineOnlyPreservingWhitespace)
        return (try? AttributedString(markdown: message.text, options: options))
            ?? AttributedString(message.text)
    }
}

/// Three pulsing dots shown while waiting for the first token.
struct TypingIndicator: View {
    @State private var animating = false

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<3, id: \.self) { index in
                Circle()
                    .frame(width: 7, height: 7)
                    .opacity(animating ? 1 : 0.3)
                    .animation(
                        .easeInOut(duration: 0.6).repeatForever().delay(Double(index) * 0.2),
                        value: animating)
            }
        }
        .foregroundStyle(.secondary)
        .onAppear { animating = true }
        .accessibilityLabel("Thinking")
    }
}
