import Foundation

#if canImport(Darwin)
import Darwin
#endif
#if os(iOS) || os(visionOS)
import os
#endif

/// Reads the real numbers for `DeviceProfile` on Apple devices.
enum DeviceProbe {

    static func current() -> DeviceProfile {
        let identifier = modelIdentifier()
        let platform = platform(for: identifier)
        let physical = ProcessInfo.processInfo.physicalMemory

        return DeviceProfile(
            platform: platform,
            modelIdentifier: identifier,
            physicalMemoryBytes: physical,
            appMemoryBudgetBytes: liveMemoryBudget(),
            memoryBandwidthGBps: nil,  // estimated from platform and RAM
            isSimulator: isSimulator
        )
    }

    static var isSimulator: Bool {
        #if targetEnvironment(simulator)
        return true
        #else
        return false
        #endif
    }

    /// Memory this process can still allocate before iOS terminates it.
    /// Returns nil where there is no such API (macOS), so the estimate is used instead.
    private static func liveMemoryBudget() -> UInt64? {
        #if (os(iOS) || os(visionOS)) && !targetEnvironment(simulator)
        let available = os_proc_available_memory()
        return available > 0 ? UInt64(available) : nil
        #else
        return nil
        #endif
    }

    private static func platform(for identifier: String) -> DeviceProfile.Platform {
        #if os(macOS)
        return .mac
        #elseif os(visionOS)
        return .visionPro
        #else
        if identifier.hasPrefix("iPad") { return .iPad }
        if identifier.hasPrefix("iPhone") { return .iPhone }
        return .other
        #endif
    }

    /// e.g. "iPhone16,1". On the Simulator, the simulated device's identifier.
    private static func modelIdentifier() -> String {
        #if targetEnvironment(simulator)
        if let simulated = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] {
            return simulated
        }
        #endif
        #if os(macOS)
        return sysctlString("hw.model") ?? "Mac"
        #else
        return sysctlString("hw.machine") ?? "unknown"
        #endif
    }

    private static func sysctlString(_ name: String) -> String? {
        #if canImport(Darwin)
        var size = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var buffer = [CChar](repeating: 0, count: size)
        guard sysctlbyname(name, &buffer, &size, nil, 0) == 0 else { return nil }
        return buffer.withUnsafeBufferPointer { String(cString: $0.baseAddress!) }
        #else
        return nil
        #endif
    }
}
