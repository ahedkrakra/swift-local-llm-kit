# Contributing

Thanks for helping. Three ways to contribute, from easiest to most involved:

1. **Device reports.** Run the demo app and open a [Device report](../../issues/new?template=device-report.yml) issue. Real numbers from real phones are the most valuable thing right now.
2. **Models.** Add an MLX model to `ModelSpec.defaultCatalog` (`Sources/LocalLLMKitCore/ModelSpec.swift`). Include its parameter count, layers, KV heads and head dim from the model's `config.json`, and a test that shows which devices pick it.
3. **Code.** Pick an item from the roadmap in the README, or fix an open issue.

## Setup

```bash
git clone https://github.com/ahedkrakra/swift-local-llm-kit
cd swift-local-llm-kit
xcodebuild -downloadComponent MetalToolchain   # once, Xcode 26+
open Package.swift                             # click "Trust & Enable" for the MLX macros
```

## Tests

```bash
xcodebuild test -scheme LocalLLMKit-Package -destination 'platform=macOS' -skipMacroValidation
```

Use `xcodebuild`, not `swift test`: the SwiftPM command line can't compile MLX's Metal shaders.

The fit math lives in `LocalLLMKitCore` and has no MLX or UI dependency, so most logic changes can be tested without a GPU.

## Pull requests

- Keep PRs small and focused.
- Add or update tests for any change to `LocalLLMKitCore`.
- Run the demo app on a real device for any change to `LocalLLMKit`.
