import Testing
@testable import PressureCore

@Suite("Why a reading struggled")
struct StatusTallyTests {
    @Test("troubles come most common first, as shares of the whole test, and good frames are not a trouble")
    func shares() {
        var tally = StatusTally()
        for _ in 0..<5 { tally.add("Good", isTrouble: false) }
        tally.add("Hold still", isTrouble: true)
        for _ in 0..<4 { tally.add("Move closer", isTrouble: true) }
        #expect(tally.troubles == [.init(hint: "Move closer", share: 0.4), .init(hint: "Hold still", share: 0.1)])
        #expect(StatusTally().troubles.isEmpty)
    }
}
