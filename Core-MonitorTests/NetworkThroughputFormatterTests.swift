import XCTest
@testable import Core_Monitor

final class NetworkThroughputFormatterTests: XCTestCase {
    func testFormatterHandlesByteKilobyteAndMegabyteRanges() {
        XCTAssertEqual(NetworkThroughputFormatter.compactRate(bytesPerSecond: 0, unit: .bytes), "0 B/s")
        XCTAssertEqual(NetworkThroughputFormatter.compactRate(bytesPerSecond: 845, unit: .bytes), "845 B/s")
        XCTAssertEqual(NetworkThroughputFormatter.compactRate(bytesPerSecond: 12_400, unit: .bytes), "12 KB/s")
        XCTAssertEqual(NetworkThroughputFormatter.compactRate(bytesPerSecond: 1_550_000, unit: .bytes), "1.6 MB/s")
    }

    func testFormatterUsesAbsoluteValueForTrendDeltas() {
        XCTAssertEqual(NetworkThroughputFormatter.compactRate(bytesPerSecond: -8_400, unit: .bytes), "8.4 KB/s")
    }

    func testAbbreviatedFormatterProducesMenuBarFriendlyUnits() {
        XCTAssertEqual(NetworkThroughputFormatter.abbreviatedRate(bytesPerSecond: 925, unit: .bytes), "925 B")
        XCTAssertEqual(NetworkThroughputFormatter.abbreviatedRate(bytesPerSecond: 12_400, unit: .bytes), "12 K")
        XCTAssertEqual(NetworkThroughputFormatter.abbreviatedRate(bytesPerSecond: 1_550_000, unit: .bytes), "1.6 M")
    }

    func testBitRatesUseDecimalNetworkUnits() {
        XCTAssertEqual(NetworkThroughputFormatter.compactRate(bytesPerSecond: 0, unit: .bits), "0 bps")
        XCTAssertEqual(NetworkThroughputFormatter.compactRate(bytesPerSecond: 100, unit: .bits), "800 bps")
        XCTAssertEqual(NetworkThroughputFormatter.compactRate(bytesPerSecond: 12_400, unit: .bits), "99 Kbps")
        XCTAssertEqual(NetworkThroughputFormatter.compactRate(bytesPerSecond: 125_000, unit: .bits), "1.0 Mbps")
        XCTAssertEqual(NetworkThroughputFormatter.compactRate(bytesPerSecond: 12_500_000, unit: .bits), "100 Mbps")
        XCTAssertEqual(NetworkThroughputFormatter.compactRate(bytesPerSecond: 312_500_000, unit: .bits), "2.5 Gbps")
        XCTAssertEqual(NetworkThroughputFormatter.compactRate(bytesPerSecond: .infinity, unit: .bits), "0 bps")
    }

    func testAbbreviatedBitRatesDifferFromByteRates() {
        XCTAssertEqual(NetworkThroughputFormatter.abbreviatedRate(bytesPerSecond: 12_400, unit: .bits), "99 Kb")
        XCTAssertEqual(NetworkThroughputFormatter.abbreviatedRate(bytesPerSecond: 12_500_000, unit: .bits), "100 Mb")
    }

    func testTouchBarRatesInBothUnits() {
        XCTAssertEqual(NetworkThroughputFormatter.touchBarRate(bytesPerSecond: 0, unit: .bytes), "0 KB/s")
        XCTAssertEqual(NetworkThroughputFormatter.touchBarRate(bytesPerSecond: 13_000, unit: .bytes), "13 KB/s")
        XCTAssertEqual(NetworkThroughputFormatter.touchBarRate(bytesPerSecond: 12_500_000, unit: .bytes), "12.5 MB/s")
        XCTAssertEqual(NetworkThroughputFormatter.touchBarRate(bytesPerSecond: 13_000, unit: .bits), "104 Kbps")
        XCTAssertEqual(NetworkThroughputFormatter.touchBarRate(bytesPerSecond: 12_500_000, unit: .bits), "100.0 Mbps")
    }

    @MainActor
    func testMenuBarLabelFollowsTheUnit() {
        let bytes = SingleMenuBarItemController.networkStatusLabel(download: 12_500_000, upload: 4_000, unit: .bytes)
        XCTAssertEqual(bytes.text, "↓12M")
        let bits = SingleMenuBarItemController.networkStatusLabel(download: 12_500_000, upload: 4_000, unit: .bits)
        XCTAssertEqual(bits.text, "↓100Mb")
        // The unit changes the text only. Idle traffic still dims at the same rate.
        let idle = SingleMenuBarItemController.networkStatusLabel(download: 0, upload: 900, unit: .bits)
        XCTAssertEqual(idle.text, "↑7.2Kb")
        XCTAssertEqual(idle.tone, .secondary)
    }

    func testStoredUnitDefaultsToBytes() throws {
        let suiteName = "NetworkSpeedUnitTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        XCTAssertEqual(NetworkSpeedUnit.stored(in: defaults), .bytes)
        defaults.set(NetworkSpeedUnit.bits.rawValue, forKey: NetworkSpeedUnit.defaultsKey)
        XCTAssertEqual(NetworkSpeedUnit.stored(in: defaults), .bits)
        defaults.set("furlongs", forKey: NetworkSpeedUnit.defaultsKey)
        XCTAssertEqual(NetworkSpeedUnit.stored(in: defaults), .bytes)
    }
}
