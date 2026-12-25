import Foundation
import Observation
import PressureCore

/// Where the golfer and the phone are, which is what is being tested.
enum Position: String, CaseIterable, Identifiable {
    case facing = "Facing phone"
    case overBall = "Over the ball"
    case floor = "Phone on floor"

    var id: Self { self }

    var instruction: String {
        switch self {
        case .facing: "Phone on a stand. Stand at putting distance and look at it."
        case .overBall: "Phone on a stand in front of you. Take your putting stance and look down at the ball."
        case .floor: "Phone just past the ball, screen up, tilted at your face. Take your putting stance."
        }
    }
}

struct TestRun: Identifiable {
    let id = UUID()
    let position: Position
    let time: DateInterval
    let result: PulseResult
    let troubles: [StatusTally.Trouble]
    var watchBPM: Double?
}

/// Runs one timed pulse test at a time. Results stay in memory only.
@MainActor @Observable
final class PulseTest {
    static let seconds = 60

    let meter = PulseMeter.shared
    private(set) var runs: [TestRun] = []
    private(set) var isRunning = false
    private var work: Task<Void, Never>?

    func start(_ position: Position) {
        guard !isRunning else { return }
        isRunning = true
        let began = Date.now
        work = Task {
            if await meter.measure(until: { $1 >= Double(Self.seconds) }) {
                runs.insert(TestRun(position: position, time: DateInterval(start: began, end: .now), result: meter.log.result(seconds: Self.seconds),
                                    troubles: meter.statuses.troubles), at: 0)
            }
            isRunning = false
        }
    }

    /// Ends early, without a result.
    func cancel() { work?.cancel() }

    func setWatch(_ bpm: Double?, for id: TestRun.ID) {
        guard let index = runs.firstIndex(where: { $0.id == id }) else { return }
        runs[index].watchBPM = bpm
    }
}
