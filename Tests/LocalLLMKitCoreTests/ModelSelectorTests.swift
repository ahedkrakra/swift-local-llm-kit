import XCTest
@testable import LocalLLMKitCore

final class FitCalculatorTests: XCTestCase {

    func testWeightBytesUseEffectiveBits() {
        // 4.0B params × 4.5 bits ÷ 8 = 2.25 GB
        XCTAssertEqual(ModelSpec.qwen3_4B.weightBytes, 2_250_000_000)
    }

    func testKVCacheBytes() {
        // 2 × 36 layers × 8 heads × 128 dim × 2 bytes = 147,456 bytes per token
        XCTAssertEqual(ModelSpec.qwen3_4B.kvCacheBytes(contextTokens: 1), 147_456)
        XCTAssertEqual(ModelSpec.qwen3_4B.kvCacheBytes(contextTokens: 4096), 603_979_776)
        XCTAssertEqual(ModelSpec.qwen3_4B.kvCacheBytes(contextTokens: -5), 0)
    }

    func testRequiredBytesAddUp() {
        let report = FitCalculator().report(for: .qwen3_4B, on: .iPhone16Pro)
        XCTAssertEqual(
            report.requiredBytes,
            report.weightsBytes + report.kvCacheBytes + report.overheadBytes)
    }

    func testBigModelDoesNotFitOnSmallPhone() {
        let report = FitCalculator().report(for: .qwen3_8B, on: .iPhone12)
        XCTAssertFalse(report.fits)
        XCTAssertLessThan(report.headroom, 0)
    }

    func testSpeedScalesWithBandwidth() {
        let calc = FitCalculator()
        var slow = DeviceProfile.iPhone16Pro
        slow.memoryBandwidthGBps = 30
        var fast = DeviceProfile.iPhone16Pro
        fast.memoryBandwidthGBps = 60
        let a = calc.report(for: .qwen3_1_7B, on: slow).estimatedTokensPerSecond
        let b = calc.report(for: .qwen3_1_7B, on: fast).estimatedTokensPerSecond
        XCTAssertEqual(b / a, 2, accuracy: 0.0001)
    }
}

final class ModelSelectorTests: XCTestCase {

    let selector = ModelSelector()

    func testOldPhoneGetsATinyModel() throws {
        XCTAssertEqual(try selector.bestModel(for: .iPhone12), .gemma3_1B)
    }

    func testSixGigPhoneGetsMidModel() throws {
        XCTAssertEqual(try selector.bestModel(for: .iPhone15), .qwen3_1_7B)
    }

    func testNewPhoneGetsFourB() throws {
        XCTAssertEqual(try selector.bestModel(for: .iPhone16Pro), .qwen3_4B)
    }

    func testBigDevicesGetTheLargestModel() throws {
        XCTAssertEqual(try selector.bestModel(for: .iPadProM4), .qwen3_8B)
        XCTAssertEqual(try selector.bestModel(for: .macM3Pro36), .qwen3_8B)
    }

    func testRankingIsBestFirstAndAllFit() {
        let ranked = selector.rankedCandidates(for: .iPadProM4)
        XCTAssertFalse(ranked.isEmpty)
        XCTAssertTrue(ranked.allSatisfy(\.fits))
        let tiers = ranked.map(\.model.qualityTier)
        XCTAssertEqual(tiers, tiers.sorted(by: >))
    }

    func testTooSlowModelsAreSkipped() throws {
        // Lots of RAM but very slow memory: the 8B model fits but is too slow.
        let device = DeviceProfile(
            platform: .mac, physicalMemoryBytes: 64 * .gigabyte, memoryBandwidthGBps: 20)
        let best = try selector.bestModel(for: device)
        XCTAssertNotEqual(best, .qwen3_8B)
        let report = FitCalculator().report(for: best, on: device)
        XCTAssertGreaterThanOrEqual(report.estimatedTokensPerSecond, selector.minimumTokensPerSecond)
    }

    func testNothingFitsThrowsWithSmallestModel() {
        let tiny = DeviceProfile(platform: .iPhone, physicalMemoryBytes: 1 * .gigabyte)
        XCTAssertThrowsError(try selector.bestModel(for: tiny)) { error in
            guard case ModelSelectionError.noModelFits(let smallest?) = error else {
                return XCTFail("wrong error: \(error)")
            }
            // Gemma 3 1B has more weights than Qwen3 0.6B, but its KV cache is
            // ~18x smaller (1 KV head), so it needs the least memory overall:
            // 1.07 GB vs 1.29 GB at 4k context.
            XCTAssertEqual(smallest.model, .gemma3_1B)
            XCTAssertNotNil((error as? LocalizedError)?.errorDescription)
        }
    }

    func testEmptyCatalogThrows() {
        let empty = ModelSelector(catalog: [])
        XCTAssertThrowsError(try empty.bestModel(for: .macM3Pro36)) { error in
            XCTAssertEqual(error as? ModelSelectionError, .noModelFits(smallest: nil))
        }
    }

    func testCustomCatalogIsRespected() throws {
        let only = ModelSelector(catalog: [.llama3_2_1B])
        XCTAssertEqual(try only.bestModel(for: .macM3Pro36), .llama3_2_1B)
    }
}
