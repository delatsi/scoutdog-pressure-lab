import Foundation
import Testing
@testable import PressureCore

@Suite("Checking the camera against an Apple Watch")
struct WatchCheckTests {
    private func at(_ seconds: Double) -> Date { Date(timeIntervalSince1970: 1_000 + seconds) }
    private func watch(_ pulses: [(Double, Double)]) -> [WatchPulse] {
        pulses.map { WatchPulse(date: at($0.0), bpm: $0.1) }
    }

    @Test("each camera reading is matched to the nearest watch reading, within 15 seconds")
    func matches() {
        var round = Round(date: at(0), calmBPM: 70)
        round.record(made: true, bpm: 74, readAt: at(100))
        round.record(made: true, bpm: 80, readAt: at(200))
        let matches = round.matches(in: watch([(90, 60), (104, 72), (216, 90)]))
        #expect(matches == [WatchMatch(putt: 1, camera: 74, watch: 72)])
    }

    @Test("putts with no reading, or saved before times were kept, are left out")
    func nothingToMatch() {
        var round = Round(date: at(0), calmBPM: 70)
        round.record(made: true, bpm: nil, readAt: at(100))
        round.record(made: true, bpm: 74, readAt: nil)
        #expect(round.matches(in: watch([(100, 72)])).isEmpty)
        #expect(round.readingTimes == nil)
    }

    @Test("the time to ask Health about covers every reading, with room to match")
    func times() {
        var round = Round(date: at(0), calmBPM: 70)
        round.record(made: true, bpm: 74, readAt: at(100))
        round.record(made: true, bpm: 80, readAt: at(200))
        #expect(round.readingTimes == DateInterval(start: at(85), end: at(215)))
    }

    @Test("the watch's own pulse over a test is its median")
    func median() {
        #expect(watch([(1, 70), (2, 90), (3, 72)]).medianBPM == 72)
        #expect(watch([]).medianBPM == nil)
    }

    @Test("a putt saved before times were kept still opens")
    func oldFile() throws {
        let old = Data(#"{"made":true,"bpm":74,"stake":2}"#.utf8)
        let putt = try JSONDecoder().decode(Putt.self, from: old)
        #expect(putt.bpm == 74)
        #expect(putt.readAt == nil)
    }
}
