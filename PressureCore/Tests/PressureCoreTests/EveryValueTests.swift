import Observation
import Testing
@testable import PressureCore

@MainActor @Observable
private final class Source { var payload: [Int] = [] }

@Suite("Catching every payload") @MainActor
struct EveryValueTests {
    @Test("a pulse is caught even when an empty payload replaces it straight away")
    func burst() {
        let source = Source()
        var caught: [Int] = []
        let every = EveryValue(of: { source.payload }) { caught += $0 }
        every.start()
        for i in 1...50 {
            source.payload = [i]
            source.payload = []
        }
        every.stop()
        #expect(caught == Array(1...50))
    }

    @Test("the last payload is caught on stopping, and nothing after")
    func stop() {
        let source = Source()
        var caught: [Int] = []
        let every = EveryValue(of: { source.payload }) { caught += $0 }
        every.start()
        source.payload = [1]
        every.stop()
        source.payload = [2]
        source.payload = [3]
        #expect(caught == [1])
    }
}
