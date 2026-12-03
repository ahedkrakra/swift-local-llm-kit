import Foundation

public enum ModelSelectionError: Error, LocalizedError, Equatable {
    /// Nothing in the catalog fits. Carries the smallest model's report so the
    /// app can explain how far off it is.
    case noModelFits(smallest: FitReport?)

    public var errorDescription: String? {
        switch self {
        case .noModelFits(let smallest?):
            let needMB = smallest.requiredBytes / .megabyte
            let haveMB = smallest.usableBudgetBytes / .megabyte
            return "No on-device model fits. The smallest (\(smallest.model.displayName)) needs about \(needMB) MB, and this app can use about \(haveMB) MB."
        case .noModelFits(nil):
            return "No on-device model fits, because the model catalog is empty."
        }
    }
}

/// Picks the best model a device can run.
///
/// "Best" = highest `qualityTier` among models that fit in memory and are
/// estimated to run at least `minimumTokensPerSecond`. Ties go to the faster one.
public struct ModelSelector: Sendable {

    public var catalog: [ModelSpec]
    public var calculator: FitCalculator
    /// Below this speed a chat feels broken, so such models are skipped.
    public var minimumTokensPerSecond: Double

    public init(
        catalog: [ModelSpec] = ModelSpec.defaultCatalog,
        calculator: FitCalculator = FitCalculator(),
        minimumTokensPerSecond: Double = 8
    ) {
        self.catalog = catalog
        self.calculator = calculator
        self.minimumTokensPerSecond = minimumTokensPerSecond
    }

    /// Every catalog model checked against the device, in catalog order.
    public func reports(for device: DeviceProfile) -> [FitReport] {
        catalog.map { calculator.report(for: $0, on: device) }
    }

    /// Models that are usable on this device, best first.
    public func rankedCandidates(for device: DeviceProfile) -> [FitReport] {
        reports(for: device)
            .filter { $0.fits && $0.estimatedTokensPerSecond >= minimumTokensPerSecond }
            .sorted {
                if $0.model.qualityTier != $1.model.qualityTier {
                    return $0.model.qualityTier > $1.model.qualityTier
                }
                return $0.estimatedTokensPerSecond > $1.estimatedTokensPerSecond
            }
    }

    /// The model `.auto` will use on this device.
    public func bestModel(for device: DeviceProfile) throws -> ModelSpec {
        if let best = rankedCandidates(for: device).first {
            return best.model
        }
        let smallest = reports(for: device).min { $0.requiredBytes < $1.requiredBytes }
        throw ModelSelectionError.noModelFits(smallest: smallest)
    }
}
