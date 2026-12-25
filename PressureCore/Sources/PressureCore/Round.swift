import Foundation

public struct Putt: Codable, Equatable, Sendable {
    public let made: Bool
    /// The pulse just before the putt. Nil when the camera got no good reading.
    public let bpm: Double?
    /// The streak a miss would have cost.
    public let stake: Int
    /// When the pulse was read. Nil on putts saved before this was kept.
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

/// One go at ten putts in a row.
public struct Round: Codable, Equatable, Identifiable, Sendable {
    public static let target = 10
    public static let elevatedBPM = 10

    public let id: UUID
    public let date: Date
    /// Nil when the golfer chose to play without a calm reading.
    public let calmBPM: Double?
    public private(set) var putts: [Putt] = []
    /// The golfer's own rating, 1 to 5.
    public var nerves: Int?

    public init(date: Date, calmBPM: Double?) {
        id = UUID()
        self.date = date
        self.calmBPM = calmBPM
    }

    public var streak: Int { putts.reversed().prefix(while: \.made).count }

    public var bestStreak: Int { putts.map { $0.made ? $0.stake + 1 : 0 }.max() ?? 0 }

    public var isWon: Bool { bestStreak >= Self.target }

    public var puttNumber: Int { streak + 1 }

    public var stakes: String {
        switch streak {
        case 0: "Nothing to lose yet."
        case Self.target - 1: "One putt to win. Miss and you lose \(streak)."
        default: "Miss and you lose \(streak)."
        }
    }

    public mutating func record(made: Bool, bpm: Double?, readAt: Date? = nil) {
        guard !isWon else { return }
        putts.append(Putt(made: made, bpm: bpm, stake: streak, readAt: readAt))
    }

    /// Takes back the last tap.
    @discardableResult
    public mutating func undo() -> Putt? { putts.popLast() }

    /// Beats above calm, from the whole numbers the golfer sees.
    public func change(at bpm: Double?) -> Int? {
        guard let bpm, let calmBPM else { return nil }
        return Int(bpm.rounded()) - Int(calmBPM.rounded())
    }

    public func pace(at bpm: Double?) -> Pace {
        guard let change = change(at: bpm) else { return .unknown }
        return change >= Self.elevatedBPM ? .elevated : .calm
    }

    public func tally(_ pace: Pace) -> Tally {
        let these = putts.filter { self.pace(at: $0.bpm) == pace }
        return Tally(made: these.count(where: \.made), total: these.count)
    }

    /// Index into `putts`.
    public var highestPulsePutt: Int? {
        putts.indices.filter { putts[$0].bpm != nil }.max { putts[$0].bpm! < putts[$1].bpm! }
    }
}
