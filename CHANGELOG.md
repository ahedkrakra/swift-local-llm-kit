# Changelog

## 0.1.0

First public release.

- `LLMChatView`: a complete on-device chat screen with streaming, stop, Markdown and download progress.
- `.auto` model choice: Apple Intelligence when available, otherwise the best MLX model that fits the device's memory budget.
- `LocalLLMKitCore`: memory and speed estimates (`FitCalculator`), model ranking (`ModelSelector`), built-in catalog of 7 models.
- `LLMDeviceReportView`: shows which models a device can run.
- `EchoBackend` for SwiftUI previews and the Simulator.
- Demo app in `Examples/ChatDemo`.
