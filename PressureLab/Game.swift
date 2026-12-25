import Foundation
import Observation
import PressureCore

/// Walks one golfer through a round: a calm reading, then sets of five putts with
/// a Reset after each one made in full, until they stop.
@MainActor @Observable
final class Game {
    enum Step: Equatable {
        case home
        case calm
        case calmDone
        /// Putting five, then one tap for how they went.
        case set
        /// Away from the ball, facing the phone.
        case reset
        case summary
    }

    /// The longest to look for a calm pulse once the golfer has lined up.
    static let calmLimit = 75.0
    /// After this long without a good reading, the golfer may putt anyway.
    static let skipSeconds = 20.0

    let meter = PulseMeter.shared
    private(set) var step = Step.home
    private(set) var round = Round(date: .now, calmBPM: nil)
    private(set) var history: [Round] = []
    private(set) var isMeasuring = false
    private(set) var calmFailed = false
    private(set) var saveProblem: String?
    /// The meter's numbers belong to this reading, not the one winding down.
    private(set) var isLive = false
    private var turn = 0
    private var work: Task<Void, Never>?
    private let store = RoundStore(file: .applicationSupportDirectory.appending(path: "Rounds/rounds.json"))

    init() { reload() }

    var canSkip: Bool { step == .reset && (!isMeasuring || waited >= Self.skipSeconds) }
    var elapsed: Double { isLive ? meter.elapsed : 0 }
    var waited: Double { isLive ? meter.waited : 0 }
    var hasLinedUp: Bool { isLive && meter.hasLinedUp }
    /// Out of `PulseLog.calmReadings`.
    var calmProgress: Int { isLive ? meter.log.goodReadings(at: meter.elapsed) : 0 }
    var livePulse: PulseReading? { isLive ? meter.latest : nil }

    // MARK: Playing

    func start() {
        step = .calm
        calmFailed = false
        measure(until: { $0.calmBPM(at: $1) != nil || $1 >= Self.calmLimit }) { [self] finished in
            if finished, let calm = meter.log.calmBPM(at: meter.elapsed) {
                round = Round(date: .now, calmBPM: calm)
                step = .calmDone
            } else {
                calmFailed = true
            }
        }
    }

    func playWithoutCalm() {
        round = Round(date: .now, calmBPM: nil)
        calmFailed = false
        startSet()
    }

    func startSet() { step = .set }

    func readPulse() {
        step = .reset
        measure(until: { $0.settledBPM(at: $1) != nil }) { [self] finished in
            guard finished, let bpm = meter.log.settledBPM(at: meter.elapsed) else { return }
            finishReset(bpm: bpm, readAt: .now)
        }
    }

    func skipReading() {
        guard canSkip else { return }
        work?.cancel()
        finishReset(bpm: nil, readAt: nil)
    }

    private func finishReset(bpm: Double?, readAt: Date?) {
        round.addReset(bpm: bpm, readAt: readAt)
        save()
        step = .set
    }

    /// `missedOn` counts from 1. Nil when all five went in.
    func recordSet(missedOn: Int?) {
        guard step == .set else { return }
        round.recordSet(missedOn: missedOn)
        save()
        if round.needsReset { readPulse() }
    }

    /// Back to the set that was tapped wrong.
    func undo() {
        work?.cancel()
        round.undoSet()
        if round.putts.isEmpty { attempt { try store.delete(round.id) } } else { save() }
        step = .set
    }

    func end() {
        guard !round.putts.isEmpty else { return goHome() }
        work?.cancel()
        step = .summary
    }

    /// Before there is a round to end.
    func goHome() {
        work?.cancel()
        reload()
        step = .home
    }

    /// The camera must not run while the app is away.
    func pause() { work?.cancel() }

    func rate(_ nerves: Int) {
        round.nerves = nerves
        save()
    }

    // MARK: Saved rounds

    func delete(_ id: Round.ID) {
        attempt { try store.delete(id) }
        reload()
    }

    func deleteAll() {
        attempt { try store.deleteAll() }
        reload()
    }

    private func save() { attempt { try store.save(round) } }

    private func reload() { attempt { history = try store.load() } }

    private func attempt(_ change: () throws -> Void) {
        do {
            try change()
            saveProblem = nil
        } catch {
            saveProblem = "Saved rounds could not be read or changed."
        }
    }

    // MARK: Camera

    private func measure(until done: @escaping (PulseLog, Double) -> Bool, then: @escaping (Bool) -> Void) {
        let previous = work
        previous?.cancel()
        turn += 1
        let mine = turn
        isMeasuring = true
        isLive = false
        work = Task {
            // One reading at a time: let the last one turn the camera off first.
            await previous?.value
            var finished = false
            if !Task.isCancelled {
                isLive = true
                finished = await meter.measure(until: done)
            }
            // A newer reading has taken over.
            guard mine == turn else { return }
            isMeasuring = false
            isLive = false
            then(finished && !Task.isCancelled)
        }
    }
}
