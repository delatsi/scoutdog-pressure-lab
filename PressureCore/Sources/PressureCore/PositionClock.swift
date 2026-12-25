/// Times a reading from when the golfer first lines up with the camera, so
/// getting into place does not use up the reading. The position has to hold for
/// a moment: Presage can say OK for an instant before it has looked for a face.
public struct PositionClock: Sendable {
    static let holdSeconds = 2.0

    /// Since the camera came on.
    public private(set) var waited = 0.0
    private var placedAt: Double?
    public private(set) var hasStarted = false

    public init() {}

    /// Since the golfer lined up.
    public var elapsed: Double { hasStarted ? waited - (placedAt ?? waited) : 0 }

    public mutating func tick(at seconds: Double, isPlaced: Bool) {
        waited = seconds
        guard !hasStarted else { return }
        placedAt = isPlaced ? placedAt ?? seconds : nil
        hasStarted = placedAt.map { seconds - $0 >= Self.holdSeconds } ?? false
    }
}
