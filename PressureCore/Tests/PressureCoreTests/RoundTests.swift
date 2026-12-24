import Foundation
import Testing
@testable import PressureCore

@Suite("A round of ten in a row")
struct RoundTests {
    private func round(calm: Double? = 70, _ putts: [(Bool, Double?)] = []) -> Round {
        var round = Round(date: Date(timeIntervalSince1970: 0), calmBPM: calm)
        for (made, bpm) in putts { round.record(made: made, bpm: bpm) }
        return round
    }

    @Test("makes build the streak, and a miss sends it to zero but keeps the best")
    func streak() {
        var r = round([(true, 70), (true, 70), (true, 70)])
        #expect(r.streak == 3)
        r.record(made: false, bpm: 80)
        #expect(r.streak == 0)
        #expect(r.bestStreak == 3)
        r.record(made: true, bpm: 80)
        #expect(r.streak == 1)
        #expect(r.bestStreak == 3)
    }

    @Test("ten in a row wins, and nothing after that counts")
    func win() {
        var r = round((0..<9).map { _ in (true, 70) })
        #expect(!r.isWon)
        r.record(made: true, bpm: 90)
        #expect(r.isWon)
        r.record(made: false, bpm: 90)
        #expect(r.putts.count == 10)
        #expect(r.isWon)
    }

    @Test("ten makes with a miss among them is not a win")
    func notInARow() {
        let r = round((0..<5).map { _ in (true, 70) } + [(false, 70)] + (0..<5).map { _ in (true, 70) })
        #expect(!r.isWon)
        #expect(r.bestStreak == 5)
    }

    @Test("each putt remembers what was at stake when it was hit")
    func stake() {
        let r = round([(true, nil), (true, nil), (false, nil), (true, nil)])
        #expect(r.putts.map(\.stake) == [0, 1, 2, 0])
    }

    @Test("undo takes back a wrong tap, streak and all")
    func undo() {
        var r = round([(true, 70), (true, 71), (false, 72)])
        r.undo()
        #expect(r.streak == 2)
        #expect(r.putts.count == 2)
        r.undo(); r.undo(); r.undo()
        #expect(r.putts.isEmpty)
    }

    @Test("the stakes say which putt this is and what a miss costs")
    func stakesText() {
        #expect(round().stakes == "Nothing to lose yet.")
        #expect(round((0..<7).map { _ in (true, 70) }).stakes == "Miss and you lose 7.")
        #expect(round((0..<9).map { _ in (true, 70) }).stakes == "One putt to win. Miss and you lose 9.")
        #expect(round((0..<7).map { _ in (true, 70) }).puttNumber == 8)
        #expect(round([(true, 70), (false, 70)]).puttNumber == 1)
    }

    @Test("elevated is 10 or more above calm, and unknown without both numbers")
    func elevated() {
        let r = round(calm: 70)
        #expect(r.pace(at: 79.4) == .calm)
        #expect(r.pace(at: 80) == .elevated)
        #expect(r.pace(at: 60) == .calm)
        #expect(r.pace(at: nil) == .unknown)
        #expect(round(calm: nil).pace(at: 95) == .unknown)
        #expect(r.change(at: 83) == 13)
        #expect(r.change(at: nil) == nil)
    }

    @Test("what the screen shows and what it is called never disagree after rounding")
    func roundedAgrees() {
        // 70.4 shows as 70 and 79.6 shows as 80, so this reads "up 10".
        let r = round(calm: 70.4)
        #expect(r.change(at: 79.6) == 10)
        #expect(r.pace(at: 79.6) == .elevated)
    }

    @Test("makes are split into calm and elevated, leaving out putts with no reading")
    func split() {
        let r = round([(true, 71), (true, 72), (false, 85), (true, 90), (true, nil)])
        #expect(r.tally(.calm) == Tally(made: 2, total: 2))
        #expect(r.tally(.elevated) == Tally(made: 1, total: 2))
        #expect(r.tally(.unknown) == Tally(made: 1, total: 1))
    }

    @Test("the highest pulse putt, by its place in the round")
    func highest() {
        #expect(round([(true, 71), (false, 92), (true, nil), (true, 88)]).highestPulsePutt == 1)
        #expect(round([(true, nil)]).highestPulsePutt == nil)
        #expect(round().highestPulsePutt == nil)
    }
}

@Suite("Reading a pulse before a putt")
struct SettledPulseTests {
    private func log(_ readings: [(Double, Double, Bool)]) -> PulseLog {
        var log = PulseLog()
        for (i, r) in readings.enumerated() {
            log.add(timestamp: Int64(i + 1), at: r.0, bpm: r.1, confidence: r.2 ? 90 : 5, stable: r.2)
        }
        return log
    }

    @Test("five good readings in a row give their median")
    func settled() {
        #expect(log([(13, 80, true), (14, 84, true), (15, 82, true), (16, 83, true), (17, 90, true)]).settledBPM(at: 17) == 83)
        #expect(log([(13, 80, true), (14, 84, true), (15, 82, true), (16, 83, true)]).settledBPM(at: 16) == nil)
    }

    @Test("a bad reading among the last five means it has not settled")
    func interrupted() {
        #expect(log([(13, 80, true), (14, 84, true), (15, 82, false), (16, 83, true), (17, 90, true)]).settledBPM(at: 17) == nil)
    }

    @Test("readings from the warm-up do not count")
    func warmUp() {
        #expect(log([(8, 80, true), (9, 84, true), (13, 82, true), (14, 83, true), (15, 90, true)]).settledBPM(at: 15) == nil)
    }

    @Test("old readings do not count once the camera has lost the golfer")
    func stale() {
        let r = log([(13, 80, true), (14, 84, true), (15, 82, true), (16, 83, true), (17, 90, true)])
        #expect(r.settledBPM(at: 19) == 83)
        #expect(r.settledBPM(at: 19.5) == nil)
    }

    @Test("a gap in the middle means it has not settled")
    func gap() {
        #expect(log([(13, 80, true), (14, 84, true), (20, 82, true), (21, 83, true), (22, 90, true)]).settledBPM(at: 22) == nil)
    }

    @Test("the calm reading needs a usable pulse at least half the time")
    func calm() {
        let good = log((12...30).map { (Double($0), 70, true) }).result(seconds: 30)
        let poor = log((25...30).map { (Double($0), 70, true) }).result(seconds: 30)
        #expect(good.calmBPM == 70)
        #expect(poor.calmBPM == nil)
    }
}

@Suite("Saved rounds")
struct RoundStoreTests {
    private func store() -> RoundStore {
        RoundStore(file: FileManager.default.temporaryDirectory
            .appending(path: UUID().uuidString).appending(path: "rounds.json"))
    }

    @Test("a round comes back as it was saved, and saving again updates it")
    func roundTrip() throws {
        let store = store()
        #expect(try store.load().isEmpty)
        var r = Round(date: Date(timeIntervalSince1970: 1_000), calmBPM: 70)
        r.record(made: true, bpm: nil)
        try store.save(r)
        r.record(made: false, bpm: 88)
        r.nerves = 4
        try store.save(r)
        #expect(try store.load() == [r])
    }

    @Test("newest first")
    func order() throws {
        let store = store()
        let old = Round(date: Date(timeIntervalSince1970: 1), calmBPM: nil)
        let new = Round(date: Date(timeIntervalSince1970: 2), calmBPM: nil)
        try store.save(new)
        try store.save(old)
        #expect(try store.load().map(\.id) == [new.id, old.id])
    }

    @Test("deleting one leaves the rest, and deleting all leaves no file")
    func delete() throws {
        let store = store()
        let a = Round(date: Date(timeIntervalSince1970: 1), calmBPM: nil)
        let b = Round(date: Date(timeIntervalSince1970: 2), calmBPM: nil)
        try store.save(a)
        try store.save(b)
        try store.delete(a.id)
        #expect(try store.load() == [b])
        try store.deleteAll()
        #expect(try store.load().isEmpty)
        #expect(!FileManager.default.fileExists(atPath: store.file.path))
        try store.deleteAll()
    }

    @Test("a file that cannot be read is an error, and saving does not wipe it")
    func damaged() throws {
        let store = store()
        try store.save(Round(date: .now, calmBPM: nil))
        try Data("nope".utf8).write(to: store.file)
        #expect(throws: (any Error).self) { try store.save(Round(date: .now, calmBPM: nil)) }
        #expect(try Data(contentsOf: store.file) == Data("nope".utf8))
    }
}
