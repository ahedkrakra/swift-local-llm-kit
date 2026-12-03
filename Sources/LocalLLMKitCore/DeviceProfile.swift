import Foundation

/// What the kit knows about the device it is choosing a model for.
///
/// On a real device, `LocalLLM.currentDevice` fills this in for you.
/// You can also build one by hand, which is how the tests check the selector
/// against an iPhone 12 or an iPad Pro without owning either.
public struct DeviceProfile: Sendable, Equatable, Codable {

    public enum Platform: String, Sendable, Codable, CaseIterable {
        case iPhone, iPad, mac, visionPro, other
    }

    /// Kind of device.
    public var platform: Platform

    /// Hardware identifier, for example `iPhone16,1` or `Mac15,3`.
    public var modelIdentifier: String

    /// Total RAM in the device.
    public var physicalMemoryBytes: UInt64

    /// How much memory this app can still use before the system kills it.
    /// On iOS this comes from `os_proc_available_memory()`, which is far below
    /// total RAM. This is the number that decides whether a model fits.
    public var appMemoryBudgetBytes: UInt64

    /// Rough memory bandwidth. Token generation speed is limited by how fast
    /// the weights can be read, so this drives the speed estimate.
    public var memoryBandwidthGBps: Double

    /// MLX needs a real Metal GPU, which the Simulator does not provide.
    public var isSimulator: Bool

    public init(
        platform: Platform,
        modelIdentifier: String = "unknown",
        physicalMemoryBytes: UInt64,
        appMemoryBudgetBytes: UInt64? = nil,
        memoryBandwidthGBps: Double? = nil,
        isSimulator: Bool = false
    ) {
        self.platform = platform
        self.modelIdentifier = modelIdentifier
        self.physicalMemoryBytes = physicalMemoryBytes
        self.appMemoryBudgetBytes =
            appMemoryBudgetBytes
            ?? Self.estimatedAppBudget(physicalMemoryBytes: physicalMemoryBytes, platform: platform)
        self.memoryBandwidthGBps =
            memoryBandwidthGBps
            ?? Self.estimatedBandwidthGBps(platform: platform, physicalMemoryBytes: physicalMemoryBytes)
        self.isSimulator = isSimulator
    }

    /// Fallback when the real budget is not known.
    /// iOS lets a foreground app use roughly half of RAM (more with the
    /// `increased-memory-limit` entitlement). A Mac can give an app much more.
    public static func estimatedAppBudget(physicalMemoryBytes: UInt64, platform: Platform) -> UInt64 {
        let fraction: Double
        switch platform {
        case .iPhone: fraction = 0.50
        case .iPad, .visionPro: fraction = 0.55
        case .mac: fraction = 0.70
        case .other: fraction = 0.50
        }
        return UInt64(Double(physicalMemoryBytes) * fraction)
    }

    /// Conservative bandwidth guesses. A-series iPhones sit around 50–60 GB/s,
    /// M-series chips start around 68–100 GB/s.
    public static func estimatedBandwidthGBps(platform: Platform, physicalMemoryBytes: UInt64) -> Double {
        switch platform {
        case .iPhone: return 50
        case .iPad: return physicalMemoryBytes >= 8 * .gigabyte ? 90 : 50  // 8 GB+ iPads are M-series
        case .visionPro: return 90
        case .mac: return 100
        case .other: return 40
        }
    }
}

extension UInt64 {
    /// 1 GB = 1,000,000,000 bytes (decimal, like model file sizes on Hugging Face).
    public static let gigabyte: UInt64 = 1_000_000_000
    public static let megabyte: UInt64 = 1_000_000
}

extension DeviceProfile {
    /// Example profiles for tests, previews and docs.
    public static let iPhone12 = DeviceProfile(
        platform: .iPhone, modelIdentifier: "iPhone13,2", physicalMemoryBytes: 4 * .gigabyte)
    public static let iPhone15 = DeviceProfile(
        platform: .iPhone, modelIdentifier: "iPhone15,4", physicalMemoryBytes: 6 * .gigabyte)
    public static let iPhone16Pro = DeviceProfile(
        platform: .iPhone, modelIdentifier: "iPhone17,1", physicalMemoryBytes: 8 * .gigabyte,
        memoryBandwidthGBps: 60)
    public static let iPadProM4 = DeviceProfile(
        platform: .iPad, modelIdentifier: "iPad16,3", physicalMemoryBytes: 16 * .gigabyte,
        memoryBandwidthGBps: 120)
    public static let macM3Pro36 = DeviceProfile(
        platform: .mac, modelIdentifier: "Mac15,6", physicalMemoryBytes: 36 * .gigabyte,
        memoryBandwidthGBps: 150)
}
