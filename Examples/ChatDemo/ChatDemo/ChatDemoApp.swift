// Example app for LocalLLMKit.
//
// Open Examples/ChatDemo/ChatDemo.xcodeproj, pick your Team under
// Signing & Capabilities, and run on a real iPhone.
// MLX does not run in the Simulator; the Echo tab still works there.

import LocalLLMKit
import SwiftUI

@main
struct ChatDemoApp: App {
    var body: some Scene {
        WindowGroup {
            TabView {
                NavigationStack {
                    LLMChatView(
                        model: .auto,
                        instructions: "You are a helpful assistant. Keep answers short and clear."
                    )
                    .navigationTitle("On-device chat")
                    .navigationBarTitleDisplayMode(.inline)
                }
                .tabItem { Label("Chat", systemImage: "bubble.left.and.bubble.right") }

                NavigationStack {
                    LLMDeviceReportView()
                        .navigationTitle("What can I run?")
                }
                .tabItem { Label("Models", systemImage: "cpu") }

                NavigationStack {
                    LLMChatView(chat: LLMChat(backend: EchoBackend()))
                        .navigationTitle("Echo (no model)")
                        .navigationBarTitleDisplayMode(.inline)
                }
                .tabItem { Label("Echo", systemImage: "arrow.triangle.2.circlepath") }
            }
        }
    }
}
