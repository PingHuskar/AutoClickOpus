import Foundation

enum MouseButtonChoice: String, Codable, CaseIterable, Hashable {
    case left, middle, right

    var title: String {
        switch self {
        case .left: "Left"
        case .middle: "Middle"
        case .right: "Right"
        }
    }
}

enum ClickKind: String, Codable, CaseIterable, Hashable {
    case single, double

    var title: String { self == .single ? "Single" : "Double" }
}

enum RateUnit: String, Codable, CaseIterable, Hashable {
    case second, minute, hour

    var seconds: Double {
        switch self {
        case .second: 1
        case .minute: 60
        case .hour: 3600
        }
    }

    var short: String {
        switch self {
        case .second: "/ sec"
        case .minute: "/ min"
        case .hour: "/ hr"
        }
    }

    /// Never exceed 900 clicks per second (the original app's tested ceiling).
    var range: ClosedRange<Int> { 1...Int(Double(ClickConfig.maxPerSecond) * seconds) }
}

enum TimeUnit: String, Codable, CaseIterable, Hashable {
    case seconds, minutes

    var seconds: Double { self == .seconds ? 1 : 60 }
    var short: String { self == .seconds ? "sec" : "min" }
}

enum StopMode: String, Codable, CaseIterable, Hashable {
    case clicks, seconds, minutes

    var short: String {
        switch self {
        case .clicks: "clicks"
        case .seconds: "sec"
        case .minutes: "min"
        }
    }
}

struct ClickConfig: Codable, Equatable {
    static let maxPerSecond = 900

    var button: MouseButtonChoice = .left
    var kind: ClickKind = .single
    var rate: Int = 10
    var rateUnit: RateUnit = .second

    var startDelayEnabled = false
    var startDelay = 3
    var startDelayUnit: TimeUnit = .seconds

    var stopEnabled = false
    var stopValue = 100
    var stopMode: StopMode = .clicks

    var stationaryEnabled = false
    var stationarySeconds = 1

    /// Seconds between clicks.
    var interval: Double {
        let r = Double(min(max(rate, rateUnit.range.lowerBound), rateUnit.range.upperBound))
        return max(rateUnit.seconds / r, 1.0 / Double(Self.maxPerSecond))
    }

    var intervalDescription: String {
        let i = interval
        let perSecond = 1 / i
        if i < 1 {
            return String(format: "One click every %.0f ms  ·  %.1f per second", i * 1000, perSecond)
        } else if i < 60 {
            return String(format: "One click every %.1f s", i)
        } else {
            return String(format: "One click every %.1f min", i / 60)
        }
    }
}

/// The resolved parameters for a single run of the clicker.
struct RunPlan: Equatable {
    var button: MouseButtonChoice
    var kind: ClickKind
    var interval: Double
    var startDelay: Double = 0
    var stopAfterSeconds: Double?
    var stopAfterClicks: Int?
    var stationarySeconds: Double?

    init(config c: ClickConfig, advanced: Bool) {
        button = c.button
        kind = c.kind
        interval = c.interval
        guard advanced else { return }
        if c.startDelayEnabled { startDelay = Double(c.startDelay) * c.startDelayUnit.seconds }
        if c.stopEnabled {
            switch c.stopMode {
            case .clicks: stopAfterClicks = max(1, c.stopValue)
            case .seconds: stopAfterSeconds = Double(max(1, c.stopValue))
            case .minutes: stopAfterSeconds = Double(max(1, c.stopValue)) * 60
            }
        }
        if c.stationaryEnabled { stationarySeconds = Double(max(1, c.stationarySeconds)) }
    }
}
