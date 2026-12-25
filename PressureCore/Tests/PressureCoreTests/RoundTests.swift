import Foundation
import Testing
@testable import PressureCore

@Suite("A round of sets and Resets")
struct RoundTests {
    private func round(calm: Double? = 70) -> Round { Round(date: Date(timeIntervalSince1970: 0), calmBPM: calm) }

    @Test("a set of five made adds five to the streak, and earns a Reset")
    func madeAll() {
        var r = round()
        #expect(!r.needsReset)
        r.recordSet(missedOn: nil)
        #expect(r.streak == 5)
        #expect(r.putts.count == 5)
        #expect(r.needsReset)
        r.addReset(bpm: 80, readAt: nil)
        #expect(!r.needsReset)
        r.recordSet(missedOn: nil)
        #expect(r.streak == 10)
        #expect(r.needsReset)
    }

    @Test("a miss ends the set there: streak to zero, best kept, no Reset")
    func missed() {
        var r = round()
        r.recordSet(missedOn: nil)
        r.addReset(bpm: 80, readAt: nil)
        r.recordSet(missedOn: 3)
        #expect(r.putts.map(\.made) == [true, true, true, true, true, true, true, false])
        #expect(r.putts.map(\.stake) == [0, 1, 2, 3, 4, 5, 6, 7])
        #expect(r.streak == 0)
        #expect(r.bestStreak == 7)
        #expect(!r.needsReset)
    }

    @Test("a miss on a putt that is not in the set is ignored", arguments: [0, 6, -1])
    func badMiss(putt: Int) {
        var r = round()
        r.recordSet(missedOn: putt)
        #expect(r.putts.isEmpty)
    }

    @Test("the screen says which putts these are and what a miss costs")
    func stakes() {
        var r = round()
        #expect(r.puttsAhead == 1...5)
        #expect(r.stakes == "Nothing to lose yet.")
        r.recordSet(missedOn: nil)
        #expect(r.puttsAhead == 6...10)
        #expect(r.stakes == "Miss and you lose 5.")
        r.recordSet(missedOn: 1)
        #expect(r.puttsAhead == 1...5)
    }

    @Test("undo takes back the whole last set, and the Reset it earned")
    func undo() {
        var r = round()
        r.recordSet(missedOn: 2)
        r.recordSet(missedOn: nil)
        r.addReset(bpm: 80, readAt: nil)
        r.recordSet(missedOn: 3)
        r.undoSet()
        #expect(r.putts.count == 7)
        #expect(r.streak == 5)
        #expect(r.resets.count == 1)
        #expect(!r.needsReset)
        r.undoSet()
        #expect(r.putts.count == 2)
        #expect(r.resets.isEmpty)
        r.undoSet()
        #expect(r.putts.isEmpty)
        r.undoSet()
        #expect(r.putts.isEmpty)
    }

    @Test("routine: the first putt after each Reset, apart from all the others")
    func routine() {
        var r = round()
        #expect(r.afterReset == Tally(made: 0, total: 0))
        r.recordSet(missedOn: nil)
        r.addReset(bpm: 80, readAt: nil)
        r.recordSet(missedOn: nil)
        r.addReset(bpm: nil, readAt: nil)
        r.recordSet(missedOn: 1)
        r.recordSet(missedOn: nil)
        r.addReset(bpm: 90, readAt: nil)
        // Two Resets were putted after. The third has no putt yet.
        #expect(r.afterReset == Tally(made: 1, total: 2))
        #expect(r.otherPutts == Tally(made: 14, total: 14))
    }

    @Test("composure: each Reset keeps the streak it came at, and none is made up")
    func composure() {
        var r = round()
        r.recordSet(missedOn: nil)
        r.addReset(bpm: 80, readAt: nil)
        r.recordSet(missedOn: nil)
        r.addReset(bpm: nil, readAt: nil)
        #expect(r.readings.map(\.streak) == [5, 10])
        #expect(r.readings.map(\.bpm) == [80, nil])
    }

    @Test("elevated is 10 or more above calm, and unknown without both numbers")
    func elevated() {
        let r = round()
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

    @Test("a round saved under the ten in a row rules still opens, with its readings")
    func oldRound() throws {
        let old = Data(#"[{"id":"6F9619FF-8B86-D011-B42D-00CF4FC964FF","date":0,"calmBPM":70,"nerves":3,"putts":[{"made":true,"bpm":74,"stake":0},{"made":true,"stake":1},{"made":false,"bpm":85,"stake":2,"readAt":9}]}]"#.utf8)
        let r = try #require(JSONDecoder().decode([Round].self, from: old).first)
        #expect(r.bestStreak == 2)
        #expect(r.nerves == 3)
        #expect(r.resets.isEmpty)
        #expect(r.readings.map(\.streak) == [0, 2])
        #expect(r.readings.map(\.bpm) == [74, 85])
        #expect(r.afterReset.total == 0)
    }
}

@Suite("Reading a pulse at a Reset")
struct SettledPulseTests {
    private func log(_ readings: [(Double, Double, Bool)]) -> PulseLog {
        var log = PulseLog()
        for (i, r) in readings.enumerated() {
            log.add(timestamp: Int64(i + 1), at: r.0, bpm: r.1, confidence: r.2 ? 90 : 5, stable: r.2)
        }
        return log
    }

    @Test("three good readings in a row settle on the middle one")
    func settles() {
        #expect(log([(13, 80, true), (14, 84, true), (15, 82, true)]).settledBPM(at: 15) == 82)
        #expect(log([(13, 80, true), (14, 84, true)]).settledBPM(at: 14) == nil)
    }

    @Test("one poor reading starts the three again")
    func poorReading() {
        #expect(log([(13, 80, true), (14, 84, true), (15, 82, false), (16, 83, true), (17, 90, true)]).settledBPM(at: 17) == nil)
    }

    @Test("readings from the warm-up do not count")
    func warmUp() {
        #expect(log([(11, 84, true), (13, 82, true), (14, 83, true)]).settledBPM(at: 14) == nil)
    }

    @Test("a pulse that has gone quiet is not the pulse now")
    func stale() {
        let r = log([(15, 82, true), (16, 83, true), (17, 90, true)])
        #expect(r.settledBPM(at: 19) == 83)
        #expect(r.settledBPM(at: 19.5) == nil)
    }

    @Test("three readings with a dropout between them are not three in a row")
    func gap() {
        #expect(log([(13, 80, true), (20, 82, true), (21, 83, true)]).settledBPM(at: 21) == nil)
    }

    @Test("calm is the median of ten good readings, however late they come")
    func calm() {
        let late = (0..<10).map { (Double(50 + $0), Double(66 + $0), true) }
        #expect(log(late).calmBPM(at: 59) == 71)
        #expect(log(Array(late.dropLast())).calmBPM(at: 58) == nil)
    }

    @Test("a poor reading among them does not start calm again, but old ones run out")
    func calmDropouts() {
        var some = (0..<10).map { (Double(20 + $0), 70.0, true) }
        some.insert((24.5, 99, false), at: 5)
        #expect(log(some).calmBPM(at: 29) == 70)
        #expect(log(some).goodReadings(at: 29) == 10)
        #expect(log(some).calmBPM(at: 36) == nil)
        #expect(log([(5, 70, true), (13, 70, true)]).goodReadings(at: 13) == 1)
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
        r.recordSet(missedOn: nil)
        try store.save(r)
        r.addReset(bpm: 88, readAt: .init(timeIntervalSince1970: 1_060))
        r.recordSet(missedOn: 2)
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
