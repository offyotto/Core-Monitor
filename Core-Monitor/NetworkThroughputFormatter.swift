import Foundation

/// How network speeds are shown. Sampling always stays in bytes per second.
enum NetworkSpeedUnit: String, CaseIterable, Identifiable {
    case bytes
    case bits

    static let defaultsKey = "coremonitor.networkSpeedUnit"

    /// The saved choice, or bytes when nothing valid is saved.
    static var current: NetworkSpeedUnit { stored(in: .standard) }

    static func stored(in defaults: UserDefaults) -> NetworkSpeedUnit {
        defaults.string(forKey: defaultsKey).flatMap(NetworkSpeedUnit.init(rawValue:)) ?? .bytes
    }

    var id: Self { self }

    var title: String {
        switch self {
        case .bytes: return "KB/s, MB/s"
        case .bits: return "Kbps, Mbps"
        }
    }

    fileprivate var multiplier: Double {
        switch self {
        case .bytes: return 1
        case .bits: return 8
        }
    }

    fileprivate var rateUnits: [String] {
        switch self {
        case .bytes: return ["B/s", "KB/s", "MB/s", "GB/s", "TB/s"]
        case .bits: return ["bps", "Kbps", "Mbps", "Gbps", "Tbps"]
        }
    }

    // The bit units keep their "b", so a short label never reads as bytes.
    fileprivate var abbreviatedUnits: [String] {
        switch self {
        case .bytes: return ["B", "K", "M", "G", "T"]
        case .bits: return ["b", "Kb", "Mb", "Gb", "Tb"]
        }
    }
}

enum NetworkThroughputFormatter {
    static func compactRate(bytesPerSecond: Double, unit: NetworkSpeedUnit = .current) -> String {
        formattedValue(bytesPerSecond * unit.multiplier, units: unit.rateUnits)
    }

    static func abbreviatedRate(bytesPerSecond: Double, unit: NetworkSpeedUnit = .current) -> String {
        formattedValue(bytesPerSecond * unit.multiplier, units: unit.abbreviatedUnits)
    }

    /// Touch Bar labels start at the kilo unit and keep one decimal from the mega unit up.
    static func touchBarRate(bytesPerSecond: Double, unit: NetworkSpeedUnit = .current) -> String {
        let value = bytesPerSecond * unit.multiplier
        return value >= 1_000_000
            ? String(format: "%.1f %@", value / 1_000_000, unit.rateUnits[2])
            : String(format: "%.0f %@", value / 1_000, unit.rateUnits[1])
    }

    private static func formattedValue(_ rate: Double, units: [String]) -> String {
        let normalized = max(abs(rate), 0)
        guard normalized.isFinite else { return "0 \(units[0])" }

        var value = normalized
        var unitIndex = 0
        while value >= 1_000, unitIndex < units.count - 1 {
            value /= 1_000
            unitIndex += 1
        }
        let decimals: Int
        switch value {
        case 0..<10 where unitIndex > 0:
            decimals = 1
        default:
            decimals = 0
        }

        return String(format: "%.\(decimals)f %@", value, units[unitIndex])
    }
}
