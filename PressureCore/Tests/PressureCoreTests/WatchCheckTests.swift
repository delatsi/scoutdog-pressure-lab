import Foundation
import Testing
@testable import PressureCore

@Suite("Checking the camera against an Apple Watch")
struct WatchCheckTests {
    private func at(_ seconds: Double) -> Date { Date(timeIntervalSince1970: 1_000 + seconds) }
    private func watch(_ pulses: [(Double, Double)]) -> [WatchPulse] {
        pulses.map { WatchPulse(date: at($0.0), bpm: $0.1) }
    }

    private func round(calm: Double? = nil, _ resets: [(Double?, Double?)]) -> Round {
        var round = Round(date: at(0), calmBPM: calm)
        for (bpm, seconds) in resets {
            round.recordSet(missedOn: nil)
            round.addReset(bpm: bpm, readAt: seconds.map(at))
        }
        return round
    }

    @Test("each camera reading is matched to the nearest watch reading, within 15 seconds")
    func matches() {
        let found = round([(74, 100), (80, 200)]).matches(in: watch([(90, 60), (104, 72), (216, 90)]))
        #expect(found == [WatchMatch(id: 0, streak: 5, camera: 74, watch: 72)])
    }

    @Test("the calm reading is matched too, at the time the round began")
    func calm() {
        let r = round(calm: 52, [(74, 100)])
        #expect(r.readingTimes == DateInterval(start: at(-15), end: at(115)))
        #expect(r.matches(in: watch([(-4, 55), (101, 72)])) == [
            WatchMatch(id: -1, streak: nil, camera: 52, watch: 55), WatchMatch(id: 0, streak: 5, camera: 74, watch: 72),
        ])
    }

    @Test("Resets with no reading, or no time, are left out")
    func nothingToMatch() {
        let r = round([(nil, 100), (74, nil)])
        #expect(r.matches(in: watch([(100, 72)])).isEmpty)
        #expect(r.readingTimes == nil)
    }

    @Test("the time to ask Health about covers every reading, with room to match")
    func times() {
        #expect(round([(74, 100), (80, 200)]).readingTimes == DateInterval(start: at(85), end: at(215)))
    }

    @Test("the watch's own pulse over a test is its median")
    func median() {
        #expect(watch([(1, 70), (2, 90), (3, 72)]).medianBPM == 72)
        #expect(watch([]).medianBPM == nil)
    }
}
