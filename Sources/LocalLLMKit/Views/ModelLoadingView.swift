import SwiftUI

/// Download and load progress for a model.
public struct ModelLoadingView: View {

    public let phase: LoadPhase
    public let modelName: String

    public init(phase: LoadPhase, modelName: String) {
        self.phase = phase
        self.modelName = modelName
    }

    public var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "cpu")
                .font(.largeTitle)
                .foregroundStyle(.tint)
            Text(title)
                .font(.headline)
            if let fraction {
                ProgressView(value: fraction)
                    .frame(maxWidth: 240)
                Text(fraction, format: .percent.precision(.fractionLength(0)))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            } else {
                ProgressView()
            }
            Text("The model is saved on this device after the first download.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var name: String { modelName.isEmpty ? "model" : modelName }

    private var title: String {
        switch phase {
        case .downloading: return "Downloading \(name)"
        case .loadingWeights: return "Loading \(name)"
        default: return "Preparing \(name)"
        }
    }

    private var fraction: Double? {
        switch phase {
        case .downloading(let value), .loadingWeights(let value):
            return min(max(value, 0), 1)
        default:
            return nil
        }
    }
}

#Preview {
    ModelLoadingView(phase: .downloading(0.42), modelName: "Qwen3 4B")
}
