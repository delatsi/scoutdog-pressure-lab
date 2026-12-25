import Testing
@testable import PressureCore

@Suite("The clock that waits for the golfer to line up")
struct PositionClockTests {
    @Test("measuring counts from the start of a position held for two seconds")
    func waits() {
        var clock = PositionClock()
        clock.tick(at: 6, isPlaced: false)
        #expect(clock.waited == 6)
        #expect(!clock.hasStarted)
        clock.tick(at: 7, isPlaced: true)
        clock.tick(at: 8, isPlaced: true)
        #expect(!clock.hasStarted)
        #expect(clock.elapsed == 0)
        clock.tick(at: 9, isPlaced: true)
        #expect(clock.hasStarted)
        clock.tick(at: 10, isPlaced: true)
        #expect(clock.elapsed == 3)
    }

    @Test("a passing OK as the camera comes on does not start it")
    func falseStart() {
        var clock = PositionClock()
        clock.tick(at: 0.1, isPlaced: true)
        clock.tick(at: 1, isPlaced: true)
        clock.tick(at: 1.9, isPlaced: false)
        clock.tick(at: 12, isPlaced: false)
        #expect(!clock.hasStarted)
        clock.tick(at: 13, isPlaced: true)
        clock.tick(at: 15, isPlaced: true)
        #expect(clock.elapsed == 2)
    }

    @Test("a wobble once it is going does not stop or restart it")
    func wobble() {
        var clock = PositionClock()
        clock.tick(at: 1, isPlaced: true)
        clock.tick(at: 3, isPlaced: true)
        clock.tick(at: 5, isPlaced: false)
        clock.tick(at: 9, isPlaced: true)
        #expect(clock.elapsed == 8)
        #expect(clock.waited == 9)
    }
}
