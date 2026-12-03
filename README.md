# LocalLLMKit

[![Swift 6.2](https://img.shields.io/badge/Swift-6.2-orange.svg)](https://swift.org)
[![Platforms](https://img.shields.io/badge/platforms-iOS%2017%20%7C%20macOS%2014%20%7C%20visionOS%201-blue.svg)](#requirements)
[![SPM](https://img.shields.io/badge/SPM-compatible-brightgreen.svg)](#installation)
[![License: MIT](https://img.shields.io/badge/license-MIT-lightgrey.svg)](LICENSE)

**Private, offline AI chat for your iOS app in one line of SwiftUI.**

```swift
LLMChatView(model: .auto)
```

`.auto` uses Apple Intelligence when the device has it. Otherwise it works out which open model **this specific device** can run without iOS killing your app, downloads it once, and streams replies on the GPU with [MLX](https://github.com/ml-explore/mlx-swift). Nothing leaves the device.

<!-- Demo GIF goes here: Models tab → Chat tab streaming a reply -->

---

## Contents

- [Why](#why)
- [Requirements](#requirements)
- [Installation](#installation)
- [Quick start](#quick-start)
- [Entry points](#entry-points)
- [Usage](#usage)
- [How `.auto` picks a model](#how-auto-picks-a-model)
- [Built-in models](#built-in-models)
- [Demo app](#demo-app)
- [Shipping checklist](#shipping-checklist)
- [Troubleshooting](#troubleshooting)
- [Architecture](#architecture)
- [Roadmap](#roadmap)
- [Contributing](#contributing)
- [License](#license)

## Why

Adding on-device AI to an app today means wiring up a runtime, a model downloader, memory checks and a chat UI by hand, and then finding out on an iPhone 12 that iOS kills your app for using too much memory.

| You need | Without LocalLLMKit | With LocalLLMKit |
|---|---|---|
| A runtime | Set up MLX and tokenizers yourself | Included |
| The right model | Guess which one fits each iPhone | `.auto` works it out per device |
| Downloads | Write caching and progress code | Included, with a progress screen |
| Chat UI | Build streaming bubbles, stop button, Markdown | `LLMChatView` |
| Apple Intelligence | A second code path | Same API, used automatically when available |
| Previews and Simulator | Can't run models | `EchoBackend` |

## Requirements

| | Minimum |
|---|---|
| Xcode | 26 |
| iOS / macOS / visionOS | 17 / 14 / 1 |
| Apple Intelligence backend | iOS 26 / macOS 26 on a supported device, with Apple Intelligence turned on |
| MLX backend | A real device with an Apple GPU. **The Simulator can't run MLX models.** |

## Installation

**Xcode:** File → Add Package Dependencies… and enter:

```
https://github.com/ahedkrakra/swift-local-llm-kit
```

**Package.swift:**

```swift
dependencies: [
    .package(url: "https://github.com/ahedkrakra/swift-local-llm-kit", from: "0.1.0"),
],
targets: [
    .target(name: "MyApp", dependencies: [
        .product(name: "LocalLLMKit", package: "swift-local-llm-kit"),
    ]),
]
```

On the first build Xcode asks you to **Trust & Enable** the `MLXHuggingFaceMacros`. They come from Apple's [mlx-swift-lm](https://github.com/ml-explore/mlx-swift-lm).

Two products are available:

| Product | What's in it | Dependencies |
|---|---|---|
| `LocalLLMKit` | Everything: backends, chat state, SwiftUI views. Re-exports `LocalLLMKitCore`. | MLX, Hugging Face |
| `LocalLLMKitCore` | Just the device-fit math and model catalog | None (builds on Linux too) |

## Quick start

```swift
import SwiftUI
import LocalLLMKit

struct ContentView: View {
    var body: some View {
        NavigationStack {
            LLMChatView(
                model: .auto,
                instructions: "You are a helpful assistant. Keep answers short."
            )
            .navigationTitle("Chat")
        }
    }
}
```

Run it on a real iPhone. The first launch downloads the model (0.4–4.6 GB depending on the device) and shows progress. Later launches load it from disk.

## Entry points

Start at the top of this table and go down only when you need more control.

| Entry point | Use it when | Kind |
|---|---|---|
| [`LLMChatView`](Sources/LocalLLMKit/Views/LLMChatView.swift) | You want a finished chat screen | SwiftUI view |
| [`LLMDeviceReportView`](Sources/LocalLLMKit/Views/LLMDeviceReportView.swift) | You want a "which models can this device run?" screen | SwiftUI view |
| [`LLMChat`](Sources/LocalLLMKit/LLMChat.swift) | You're building your own chat UI | `@Observable` class |
| [`LocalLLM`](Sources/LocalLLMKit/LocalLLM.swift) | You want a model with no UI, or the current device's info | Namespace |
| [`LLMBackend`](Sources/LocalLLMKitCore/LLMBackend.swift) | You're plugging in your own runtime | Protocol |
| [`ModelSelector`](Sources/LocalLLMKitCore/ModelSelector.swift) / [`FitCalculator`](Sources/LocalLLMKitCore/FitCalculator.swift) | You only need the memory and speed math | Structs |

### `ModelChoice`

Every entry point that loads a model takes one of these:

| Case | Behaviour |
|---|---|
| `.auto` | Apple Intelligence if available, otherwise the best MLX model for this device. **Recommended.** |
| `.autoMLX` | The best MLX model for this device, ignoring Apple Intelligence |
| `.appleFoundation` | Apple Intelligence only. Fails with `LocalLLMError.appleIntelligenceUnavailable` otherwise. |
| `.mlx(ModelSpec)` | A specific model, for example `.mlx(.qwen3_4B)` |

### `LLMChat` API

| Member | Description |
|---|---|
| `init(model:instructions:selector:)` | Chat with a model picked by a `ModelChoice` |
| `init(backend:)` | Chat with any `LLMBackend`, for example `EchoBackend()` |
| `load() async` | Pick the backend, download and load the model. Safe to call again to retry. |
| `send(_:)` | Send a message and stream the reply into `messages` |
| `stop()` | Stop the reply being generated. Keeps what was generated so far. |
| `reset() async` | Clear the conversation and the model's memory of it |
| `messages: [ChatMessage]` | The conversation |
| `phase: LoadPhase` | `.idle`, `.downloading(0...1)`, `.loadingWeights(0...1)`, `.ready` or `.failed(String)` |
| `isGenerating: Bool` | Whether a reply is streaming |
| `modelName: String` | For example `"Qwen3 4B"` or `"Apple Intelligence"` |
| `lastError: String?` | The last error, for a banner |

### `LocalLLM`

| Member | Description |
|---|---|
| `makeBackend(for:instructions:selector:)` | Build a backend for a `ModelChoice`. Nothing is downloaded until `load`. Main actor. |
| `currentDevice` | This device's `DeviceProfile`: RAM, real memory budget, chip identifier |
| `isAppleModelAvailable` | Whether Apple Intelligence can be used right now |
| `fitReports(selector:)` | A `FitReport` for every catalog model on this device |

### Backends

| Type | Notes |
|---|---|
| `MLXBackend(model:instructions:temperature:maxTokens:)` | Runs an MLX model from Hugging Face. Keeps the GPU cache small and clears it on memory warnings. `unload()` frees the model. |
| `AppleFoundationBackend(instructions:)` | Apple's on-device model. iOS 26+ / macOS 26+. |
| `EchoBackend(delay:)` | Repeats your message back word by word. For previews, the Simulator and UI tests. |

## Usage

### Pick a model yourself

```swift
LLMChatView(model: .mlx(.llama3_2_3B))   // a specific open model
LLMChatView(model: .autoMLX)             // best open model, skip Apple Intelligence
LLMChatView(model: .appleFoundation)     // Apple Intelligence only
```

### Build your own UI

```swift
struct MyChat: View {
    @State private var chat = LLMChat(model: .auto)
    @State private var draft = ""

    var body: some View {
        VStack {
            switch chat.phase {
            case .ready:
                List(chat.messages) { message in
                    MessageBubble(message: message)
                }
            case .failed(let error):
                Text(error)
            default:
                ModelLoadingView(phase: chat.phase, modelName: chat.modelName)
            }
            HStack {
                TextField("Message", text: $draft)
                Button(chat.isGenerating ? "Stop" : "Send") {
                    if chat.isGenerating { chat.stop() } else { chat.send(draft); draft = "" }
                }
            }
        }
        .task { await chat.load() }
    }
}
```

`MessageBubble` and `ModelLoadingView` are public, so you can reuse pieces of the built-in UI.

### No UI at all

```swift
@MainActor
func summarize(_ text: String) async throws -> String {
    let backend = try LocalLLM.makeBackend(for: .auto, instructions: "Summarize in one sentence.")
    try await backend.load { phase in print(phase) }

    var reply = ""
    for try await piece in backend.stream(text) {
        reply += piece
    }
    return reply
}
```

### Show what the device can run

```swift
NavigationStack {
    LLMDeviceReportView()
        .navigationTitle("On-device models")
}
```

### Just the math

```swift
import LocalLLMKitCore

let selector = ModelSelector()
let best = try selector.bestModel(for: .iPhone15)                     // .qwen3_1_7B
let report = FitCalculator().report(for: .qwen3_4B, on: .iPhone15)
print(report.fits, report.requiredBytes, report.estimatedTokensPerSecond)
```

`DeviceProfile` has presets for tests and previews: `.iPhone12`, `.iPhone15`, `.iPhone16Pro`, `.iPadProM4`, `.macM3Pro36`.

### Add your own model

Any MLX model on Hugging Face works. Take the numbers from its `config.json`:

```swift
let smolLM3 = ModelSpec(
    id: "mlx-community/SmolLM3-3B-4bit",
    displayName: "SmolLM3 3B",
    parameterCountBillions: 3.1,
    layers: 36,                // num_hidden_layers
    kvHeads: 4,                // num_key_value_heads
    headDim: 128,              // head_dim, or hidden_size / num_attention_heads
    qualityTier: 4,
    license: "Apache-2.0"
)

// Use it directly
LLMChatView(model: .mlx(smolLM3))

// Or let .auto consider it
LLMChat(model: .auto, selector: ModelSelector(catalog: ModelSpec.defaultCatalog + [smolLM3]))
```

### Tune the picker

```swift
let selector = ModelSelector(
    calculator: FitCalculator(
        contextTokens: 8192,     // reserve memory for longer chats
        safetyMargin: 0.8        // use at most 80% of the memory budget
    ),
    minimumTokensPerSecond: 12   // skip models slower than this
)
LLMChatView(chat: LLMChat(model: .auto, selector: selector))
```

### Plug in your own backend

```swift
@MainActor
final class MyServerBackend: LLMBackend {
    let kind = BackendKind.custom
    let displayName = "My server"

    func load(progress: @escaping @Sendable (LoadPhase) -> Void) async throws {
        progress(.ready)
    }

    func stream(_ prompt: String) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            // call continuation.yield(piece) as text arrives, then:
            continuation.finish()
        }
    }

    func reset() async {}
}

LLMChatView(chat: LLMChat(backend: MyServerBackend()))
```

### SwiftUI previews

```swift
#Preview {
    LLMChatView(chat: LLMChat(backend: EchoBackend()))
}
```

## How `.auto` picks a model

It does the math instead of guessing:

```
memory needed = weights + KV cache + runtime overhead (400 MB)
weights       = parameters × 4.5 bits ÷ 8                  (MLX 4-bit, incl. scales)
KV cache      = 2 × layers × kvHeads × headDim × 2 bytes × context tokens (4,096)
fits          ⇔ memory needed ≤ 85% of what iOS lets this app use
speed         ≈ memory bandwidth × 0.6 ÷ bytes read per token
```

"What iOS lets this app use" comes from `os_proc_available_memory()`: the real limit before iOS terminates the app. Total RAM is not the number that matters.

From the models that fit and run at **8 tokens/s or faster**, it takes the one with the highest quality tier.

| Device (RAM) | Picks | Needs | Est. speed |
|---|---|---|---|
| iPhone 12 (4 GB) | Gemma 3 1B | 1.1 GB | ~49 tok/s |
| iPhone 15 (6 GB) | Qwen3 1.7B | 2.0 GB | ~22 tok/s |
| iPhone 16 Pro (8 GB) | Qwen3 4B | 3.3 GB | ~14 tok/s |
| iPad Pro M4 (16 GB) | Qwen3 8B | 5.6 GB | ~15 tok/s |

These are estimates from the formula. Help replace them with measured numbers: see [Contributing](#contributing).

## Built-in models

| Model | `ModelSpec` | Download | License |
|---|---|---|---|
| Qwen3 0.6B | `.qwen3_0_6B` | 0.4 GB | Apache-2.0 |
| Gemma 3 1B | `.gemma3_1B` | 0.6 GB | Gemma Terms of Use |
| Llama 3.2 1B | `.llama3_2_1B` | 0.7 GB | Llama 3.2 Community License |
| Qwen3 1.7B | `.qwen3_1_7B` | 1.1 GB | Apache-2.0 |
| Llama 3.2 3B | `.llama3_2_3B` | 1.8 GB | Llama 3.2 Community License |
| Qwen3 4B | `.qwen3_4B` | 2.3 GB | Apache-2.0 |
| Qwen3 8B | `.qwen3_8B` | 4.6 GB | Apache-2.0 |

Weights are downloaded at runtime from [mlx-community](https://huggingface.co/mlx-community) on Hugging Face and keep their own licenses.

## Demo app

`Examples/ChatDemo` is a ready-to-run app with three tabs: **Chat** (`.auto`), **Models** (`LLMDeviceReportView`) and **Echo** (works in the Simulator).

1. Open `Examples/ChatDemo/ChatDemo.xcodeproj`.
2. Target **ChatDemo** → Signing & Capabilities → pick your Team.
3. Choose your iPhone and press Run.

## Shipping checklist

- [ ] **Add the Increased Memory Limit capability** (`com.apple.developer.kernel.increased-memory-limit`). iOS then lets the app use more memory, so `.auto` can pick a bigger model. The demo app has it.
- [ ] **Tell users about the download** before they start a chat. Models are 0.4–4.6 GB.
- [ ] **Show model licenses.** Each `ModelSpec` has a `license` field. Llama and Gemma have their own terms.
- [ ] **Test on your oldest supported device.** That's where memory limits bite.

## Troubleshooting

| Problem | Fix |
|---|---|
| Build fails while compiling `.metal` files | Xcode 26+ ships the Metal compiler separately. Run `xcodebuild -downloadComponent MetalToolchain` once. |
| `Macro "MLXHuggingFaceMacros" must be enabled` | Click the error in Xcode, then **Trust & Enable** |
| `swift build` / `swift test` fails on Metal | Use Xcode or `xcodebuild`. The SwiftPM command line can't compile MLX's Metal shaders. |
| "MLX models need a real device" | Expected in the Simulator. Use a real device, or `EchoBackend` for UI work. |
| "No on-device model fits" | The device can't run even the smallest model. Use `.appleFoundation`, add a smaller model, or lower `contextTokens`. |
| App killed while loading | Add the Increased Memory Limit capability, or pass a smaller model with `.mlx(...)` |

## Architecture

```
LocalLLMKit (iOS / macOS, MLX + SwiftUI)
├── LocalLLM            entry point: makeBackend(for:), currentDevice
├── LLMChat             @Observable chat state
├── Views               LLMChatView, LLMDeviceReportView, MessageBubble, ModelLoadingView
├── MLXBackend          mlx-swift-lm ChatSession + Hugging Face download
├── AppleFoundationBackend   FoundationModels LanguageModelSession
└── DeviceProbe         RAM, os_proc_available_memory(), hw.machine

LocalLLMKitCore (pure Swift, no dependencies)
├── DeviceProfile       what we know about a device
├── ModelSpec           a model + the built-in catalog
├── FitCalculator       memory + speed estimate → FitReport
├── ModelSelector       ranks models, picks the best one
└── LLMBackend          protocol + EchoBackend
```

## Roadmap

- [ ] Tool calling with a simple Swift API
- [ ] Save conversations across app launches
- [ ] Measured speeds from device reports in the catalog
- [ ] Theming for `LLMChatView`
- [ ] Image input for vision models
- [ ] Cancel and resume downloads

## Contributing

The most useful contribution right now: **run the demo app on your device and open a [device report](../../issues/new?template=device-report.yml)** with the model `.auto` picked and the real speed. See [CONTRIBUTING.md](CONTRIBUTING.md) for setup and tests.

## License

MIT for this code. See [LICENSE](LICENSE). Models are downloaded at runtime and keep their own licenses.

Built on [mlx-swift-lm](https://github.com/ml-explore/mlx-swift-lm) by Apple's MLX team.
