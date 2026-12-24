/// Times a reading from when the golfer first lines up with the camera, so
/// getting into place does not use up the reading.
public struct PositionClock: Sendable {
    /// Since the camera came on.
    public private(set) var waited = 0.0
    private var placedAt: Double?

    public init() {}

    public var hasStarted: Bool { placedAt != nil }

    /// Since the golfer lined up.
    public var elapsed: Double { placedAt.map { waited - $0 } ?? 0 }

    public mutating func tick(at seconds: Double, isPlaced: Bool) {
        waited = seconds
        if isPlaced, placedAt == nil { placedAt = seconds }
    }
}
