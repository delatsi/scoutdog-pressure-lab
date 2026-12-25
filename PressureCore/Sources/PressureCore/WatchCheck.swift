import Foundation

/// A pulse the Apple Watch recorded in Health.
public struct WatchPulse: Equatable, Sendable {
    public let date: Date
    public let bpm: Double

    public init(date: Date, bpm: Double) {
        self.date = date
        self.bpm = bpm
    }
}

/// One camera reading beside what the watch had at the time.
public struct WatchMatch: Equatable, Identifiable, Sendable {
    /// Its place among the round's readings.
    public let id: Int
    public let streak: Int
    public let camera: Double
    public let watch: Double
}

extension Round {
    /// Further apart than this, the two are not the same moment.
    static let matchSeconds = 15.0

    /// When the camera read a pulse in this round, with room to match. Nil when it never did.
    public var readingTimes: DateInterval? {
        let times = readings.compactMap { $0.bpm == nil ? nil : $0.readAt }
        guard let first = times.min(), let last = times.max() else { return nil }
        return DateInterval(start: first - Self.matchSeconds, end: last + Self.matchSeconds)
    }

    public func matches(in pulses: [WatchPulse]) -> [WatchMatch] {
        readings.enumerated().compactMap { i, reading in
            guard let bpm = reading.bpm, let readAt = reading.readAt else { return nil }
            func gap(_ pulse: WatchPulse) -> Double { abs(pulse.date.timeIntervalSince(readAt)) }
            guard let nearest = pulses.min(by: { gap($0) < gap($1) }), gap(nearest) <= Self.matchSeconds else { return nil }
            return WatchMatch(id: i, streak: reading.streak, camera: bpm, watch: nearest.bpm)
        }
    }
}

extension [WatchPulse] {
    public var medianBPM: Double? {
        isEmpty ? nil : map(\.bpm).sorted()[count / 2]
    }
}
