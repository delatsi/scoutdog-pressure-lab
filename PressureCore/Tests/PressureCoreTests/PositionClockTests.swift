import Testing
@testable import PressureCore

@Suite("The clock that waits for the golfer to line up")
struct PositionClockTests {
    @Test("waiting counts from the start, measuring only from the first good position")
    func waits() {
        var clock = PositionClock()
        clock.tick(at: 6, isPlaced: false)
        #expect(clock.waited == 6)
        #expect(clock.elapsed == 0)
        #expect(!clock.hasStarted)
        clock.tick(at: 7, isPlaced: true)
        clock.tick(at: 10, isPlaced: true)
        #expect(clock.hasStarted)
        #expect(clock.elapsed == 3)
    }

    @Test("a wobble after that does not stop or restart it")
    func wobble() {
        var clock = PositionClock()
        clock.tick(at: 1, isPlaced: true)
        clock.tick(at: 5, isPlaced: false)
        clock.tick(at: 9, isPlaced: true)
        #expect(clock.elapsed == 8)
        #expect(clock.waited == 9)
    }
}
