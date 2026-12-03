import SwiftUI

/// "Which models can this device run?" A list of every catalog model with
/// memory use, estimated speed and a fits / doesn't fit badge.
///
/// Great for a settings screen, and for screenshots.
public struct LLMDeviceReportView: View {

    private let device: DeviceProfile
    private let selector: ModelSelector

    public init(device: DeviceProfile? = nil, selector: ModelSelector = ModelSelector()) {
        self.device = device ?? LocalLLM.currentDevice
        self.selector = selector
    }

    public var body: some View {
        let reports = selector.reports(for: device)
        let best = try? selector.bestModel(for: device)

        List {
            Section("This device") {
                LabeledContent("Model", value: device.modelIdentifier)
                LabeledContent("RAM", value: gb(device.physicalMemoryBytes))
                LabeledContent("Available to this app", value: gb(device.appMemoryBudgetBytes))
                if LocalLLM.isAppleModelAvailable {
                    LabeledContent("Apple Intelligence", value: "Available")
                }
            }
            Section("Open models") {
                ForEach(reports) { report in
                    row(report, isBest: report.model == best)
                }
            }
        }
    }

    private func row(_ report: FitReport, isBest: Bool) -> some View {
        let usable = report.fits && report.estimatedTokensPerSecond >= selector.minimumTokensPerSecond
        return HStack(spacing: 12) {
            Image(systemName: usable ? "checkmark.circle.fill" : "xmark.circle.fill")
                .foregroundStyle(usable ? .green : .red)
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(report.model.displayName).font(.body.weight(.medium))
                    if isBest {
                        Text("Best fit")
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(.tint.opacity(0.15), in: Capsule())
                    }
                }
                Text("Needs \(gb(report.requiredBytes)) · \(report.model.license)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if report.fits {
                Text("~\(Int(report.estimatedTokensPerSecond.rounded())) tok/s")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func gb(_ bytes: UInt64) -> String {
        String(format: "%.1f GB", Double(bytes) / Double(UInt64.gigabyte))
    }
}

#Preview {
    NavigationStack {
        LLMDeviceReportView(device: .iPhone16Pro)
            .navigationTitle("On-device models")
    }
}
