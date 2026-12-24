/// How much of a test the SDK spent asking for something to change.
public struct StatusTally: Sendable {
    public struct Trouble: Equatable, Sendable {
        public let hint: String
        public let share: Double
    }

    private var total = 0
    private var counts: [String: Int] = [:]

    public init() {}

    /// Call at a steady rate.
    public mutating func add(_ hint: String, isTrouble: Bool) {
        total += 1
        if isTrouble { counts[hint, default: 0] += 1 }
    }

    /// Most common first.
    public var troubles: [Trouble] {
        counts.sorted { ($1.value, $0.key) < ($0.value, $1.key) }
            .map { Trouble(hint: $0.key, share: Double($0.value) / Double(total)) }
    }
}
