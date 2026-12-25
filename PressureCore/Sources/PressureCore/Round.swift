import Foundation

public struct Putt: Codable, Equatable, Sendable {
    public let made: Bool
    /// The streak a miss would have cost.
    public let stake: Int
    /// Only on putts from before there were Resets, when each had its own reading.
    let bpm: Double?
    let readAt: Date?

    init(made: Bool, stake: Int) {
        self.made = made
        self.stake = stake
        bpm = nil
        readAt = nil
    }
}

/// Stepping away after a full set, to face the camera and then start over.
public struct Reset: Codable, Equatable, Sendable {
    /// How many putts came before it, so the next one is `putts[afterPutts]`.
    let afterPutts: Int
    public let streak: Int
    /// Nil when the camera got no good reading.
    public let bpm: Double?
    public let readAt: Date?
}

/// How a pulse compares with the golfer's own calm one. Walking raises a pulse
/// as well as nerves do, so this never claims to know why.
public enum Pace: Sendable {
    case calm, elevated, unknown
}

public struct Tally: Equatable, Sendable {
    public let made: Int
    public let total: Int
}

/// Sets of five putts, with a Reset after each set made in full. It goes on until
/// the golfer ends it.
public struct Round: Codable, Equatable, Identifiable, Sendable {
    public static let setSize = 5
    public static let elevatedBPM = 10

    public let id: UUID
    public let date: Date
    /// Nil when the golfer chose to play without a calm reading.
    public let calmBPM: Double?
    public private(set) var putts: [Putt] = []
    public private(set) var resets: [Reset] = []
    /// The golfer's own rating, 1 to 5.
    public var nerves: Int?

    public init(date: Date, calmBPM: Double?) {
        id = UUID()
        self.date = date
        self.calmBPM = calmBPM
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(UUID.self, forKey: .id)
        date = try values.decode(Date.self, forKey: .date)
        calmBPM = try values.decodeIfPresent(Double.self, forKey: .calmBPM)
        putts = try values.decode([Putt].self, forKey: .putts)
        // Not in rounds saved before there were Resets.
        resets = try values.decodeIfPresent([Reset].self, forKey: .resets) ?? []
        nerves = try values.decodeIfPresent(Int.self, forKey: .nerves)
    }

    public var streak: Int { putts.reversed().prefix(while: \.made).count }

    public var bestStreak: Int { putts.map { $0.made ? $0.stake + 1 : 0 }.max() ?? 0 }

    /// The set to play now, counted along the streak.
    public var puttsAhead: ClosedRange<Int> { streak + 1...streak + Self.setSize }

    public var stakes: String { streak == 0 ? "Nothing to lose yet." : "Miss and you lose \(streak)." }

    // MARK: Playing

    /// One set of five. A miss, counted from 1, ends the set at that putt.
    public mutating func recordSet(missedOn: Int?) {
        if let missedOn, !(1...Self.setSize).contains(missedOn) { return }
        for putt in 1...(missedOn ?? Self.setSize) {
            putts.append(Putt(made: putt != missedOn, stake: streak))
        }
    }

    /// The Reset taken since the last putt.
    public var currentReset: Reset? { resets.last { $0.afterPutts == putts.count } }

    /// A full set was made, and the golfer has not stepped away yet.
    public var needsReset: Bool { streak > 0 && currentReset == nil }

    public mutating func addReset(bpm: Double?, readAt: Date?) {
        guard needsReset else { return }
        resets.append(Reset(afterPutts: putts.count, streak: streak, bpm: bpm, readAt: readAt))
    }

    /// Takes back the last set, and the Reset it earned.
    public mutating func undoSet() {
        guard !putts.isEmpty else { return }
        repeat { putts.removeLast() } while putts.last.map { $0.made && ($0.stake + 1) % Self.setSize != 0 } ?? false
        resets.removeAll { $0.afterPutts > putts.count }
    }

    // MARK: Pulse

    /// Beats above calm, from the whole numbers the golfer sees.
    public func change(at bpm: Double?) -> Int? {
        guard let bpm, let calmBPM else { return nil }
        return Int(bpm.rounded()) - Int(calmBPM.rounded())
    }

    public func pace(at bpm: Double?) -> Pace {
        guard let change = change(at: bpm) else { return .unknown }
        return change >= Self.elevatedBPM ? .elevated : .calm
    }

    // MARK: Looking back

    /// The first putt after each Reset, once it has been hit.
    public var afterReset: Tally { tally { resetPutts.contains($0) } }

    public var otherPutts: Tally { tally { !resetPutts.contains($0) } }

    private var resetPutts: Set<Int> { Set(resets.map(\.afterPutts)) }

    private func tally(_ belongs: (Int) -> Bool) -> Tally {
        let these = putts.indices.filter(belongs)
        return Tally(made: these.count { putts[$0].made }, total: these.count)
    }

    /// Every time the camera was faced. Rounds from before Resets had one per putt.
    public var readings: [Reset] {
        guard resets.isEmpty else { return resets }
        return putts.enumerated().compactMap { i, putt in
            putt.bpm.map { Reset(afterPutts: i, streak: putt.stake, bpm: $0, readAt: putt.readAt) }
        }
    }
}
