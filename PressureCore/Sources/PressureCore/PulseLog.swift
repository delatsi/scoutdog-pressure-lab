/// One pulse value from the camera, and when in the test it arrived.
public struct PulseReading: Equatable, Sendable {
    public let seconds: Double
    public let bpm: Double
    /// 0 to 100, as the SDK reports it.
    public let confidence: Double
    public let stable: Bool

    public init(seconds: Double, bpm: Double, confidence: Double, stable: Bool) {
        self.seconds = seconds
        self.bpm = bpm
        self.confidence = confidence
        self.stable = stable
    }

    /// Presage rates pulse for 40 to 110 BPM, and calls 40 confidence stable.
    public var isUsable: Bool {
        stable && confidence >= 40 && (40...110).contains(bpm)
    }
}

public enum PulseVerdict: Equatable, Sendable {
    case noReading
    /// Readings came and went.
    case patchy
    /// Steady, with nothing to check it against.
    case steadyUnchecked
    /// Steady, and far from the watch: confident and wrong.
    case disagrees
    case works
}

public struct PulseResult: Equatable, Sendable {
    public let firstUsableSeconds: Double?
    /// The share of the time after warm-up that a usable pulse was on hand.
    public let coverage: Double
    public let medianBPM: Double?
    public let lowBPM: Double?
    public let highBPM: Double?

    /// The pulse to call calm, if it was there at least half the time.
    public var calmBPM: Double? { coverage >= 0.5 ? medianBPM : nil }

    public func verdict(watchBPM: Double?) -> PulseVerdict {
        guard let medianBPM else { return .noReading }
        guard coverage >= 0.8 else { return .patchy }
        guard let watchBPM else { return .steadyUnchecked }
        return abs(medianBPM - watchBPM) <= 5 ? .works : .disagrees
    }
}

/// Every pulse reading in one test.
public struct PulseLog: Sendable {
    /// The SDK needs this long before a pulse means anything.
    public static let warmUpSeconds = 12
    /// Readings come once a heartbeat, so a gap this short is not a dropout.
    static let freshSeconds = 2.0

    public private(set) var readings: [PulseReading] = []
    private var lastTimestamp = Int64.min

    public init() {}

    /// `timestamp` is the SDK's own, and tells a new reading from a repeat.
    public mutating func add(timestamp: Int64, at seconds: Double, bpm: Double, confidence: Double, stable: Bool) {
        guard timestamp > lastTimestamp else { return }
        lastTimestamp = timestamp
        readings.append(PulseReading(seconds: seconds, bpm: bpm, confidence: confidence, stable: stable))
    }

    public func result(seconds: Int) -> PulseResult {
        let usable = readings.filter { $0.isUsable && $0.seconds >= Double(Self.warmUpSeconds) }
        let values = usable.map(\.bpm).sorted()
        return PulseResult(
            firstUsableSeconds: usable.first?.seconds,
            coverage: coverage(seconds: seconds),
            medianBPM: values.isEmpty ? nil : values[values.count / 2],
            lowBPM: values.first,
            highBPM: values.last
        )
    }

    /// The pulse to show before a putt: the middle of the last five readings,
    /// once five good ones have come in a row and the newest is still fresh.
    public func settledBPM(at seconds: Double) -> Double? {
        let last = readings.suffix(5)
        guard last.count == 5, let newest = last.last, seconds - newest.seconds <= Self.freshSeconds,
              last.allSatisfy({ $0.isUsable && $0.seconds >= Double(Self.warmUpSeconds) }),
              zip(last, last.dropFirst()).allSatisfy({ $1.seconds - $0.seconds <= Self.freshSeconds })
        else { return nil }
        return last.map(\.bpm).sorted()[2]
    }

    private func coverage(seconds: Int) -> Double {
        guard seconds > Self.warmUpSeconds else { return 0 }
        let ends = (Self.warmUpSeconds + 1)...seconds
        let covered = ends.filter { end in
            guard let latest = readings.last(where: { $0.seconds <= Double(end) }) else { return false }
            return latest.isUsable && Double(end) - latest.seconds <= Self.freshSeconds
        }
        return Double(covered.count) / Double(ends.count)
    }
}
