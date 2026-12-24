import Testing
@testable import PressureCore

@Suite("Pulse test log")
struct PulseLogTests {
    private func log(_ readings: [(Double, Double, Double, Bool)]) -> PulseLog {
        var log = PulseLog()
        for (i, r) in readings.enumerated() {
            log.add(timestamp: Int64(i + 1), at: r.0, bpm: r.1, confidence: r.2, stable: r.3)
        }
        return log
    }

    @Test("a reading counts only when stable, confident and in Presage's rated range")
    func usable() {
        #expect(PulseReading(seconds: 13, bpm: 70, confidence: 40, stable: true).isUsable)
        #expect(!PulseReading(seconds: 13, bpm: 70, confidence: 39, stable: true).isUsable)
        #expect(!PulseReading(seconds: 13, bpm: 70, confidence: 90, stable: false).isUsable)
        #expect(!PulseReading(seconds: 13, bpm: 111, confidence: 90, stable: true).isUsable)
        #expect(!PulseReading(seconds: 13, bpm: 39, confidence: 90, stable: true).isUsable)
        #expect(!PulseReading(seconds: 13, bpm: .nan, confidence: 90, stable: true).isUsable)
    }

    @Test("the same reading seen twice is counted once")
    func repeats() {
        var log = PulseLog()
        log.add(timestamp: 5, at: 13, bpm: 70, confidence: 90, stable: true)
        log.add(timestamp: 5, at: 14, bpm: 70, confidence: 90, stable: true)
        log.add(timestamp: 4, at: 14, bpm: 70, confidence: 90, stable: true)
        #expect(log.readings.count == 1)
    }

    @Test("coverage is the share of seconds after warm-up with a usable reading, so silence counts against it")
    func coverage() {
        let half = log([(12.2, 70, 90, true), (12.8, 71, 90, true), (13.5, 72, 90, true), (14.5, 72, 10, true)])
        let result = half.result(seconds: 16)
        #expect(result.coverage == 0.5)
        #expect(result.firstUsableSeconds == 12.2)
        #expect(log([]).result(seconds: 45).coverage == 0)
        #expect(log([]).result(seconds: 5).coverage == 0)
    }

    @Test("a slow pulse, with over a second between beats, is still full coverage")
    func slowPulse() {
        let slow = log(stride(from: 12.0, to: 30.0, by: 1.4).map { ($0, 43, 90, true) })
        #expect(slow.result(seconds: 30).coverage == 1)
    }

    @Test("the pulse is the median of usable readings, with their range")
    func pulse() {
        let result = log([(12, 70, 90, true), (13, 74, 90, true), (14, 71, 90, true), (15, 109, 5, true)]).result(seconds: 16)
        #expect(result.medianBPM == 71)
        #expect(result.lowBPM == 70)
        #expect(result.highBPM == 74)
        #expect(log([]).result(seconds: 20).medianBPM == nil)
    }

    @Test("steady needs 80 percent coverage, and within 5 of the watch when there is one")
    func verdict() {
        let steady = log((12..<22).map { (Double($0), 70, 90, true) }).result(seconds: 22)
        #expect(steady.verdict(watchBPM: nil) == .steadyUnchecked)
        #expect(steady.verdict(watchBPM: 75) == .works)
        #expect(steady.verdict(watchBPM: 76) == .disagrees)
        let patchy = log((12..<17).map { (Double($0), 70, 90, true) }).result(seconds: 22)
        #expect(patchy.verdict(watchBPM: 70) == .patchy)
        #expect(log([]).result(seconds: 22).verdict(watchBPM: 70) == .noReading)
    }
}
