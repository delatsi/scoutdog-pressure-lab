import Foundation
import Observation
import PressureCore
import SmartSpectra

/// The front camera as a pulse meter, on only while something is being measured.
@MainActor @Observable
final class PulseMeter {
    static let shared = PulseMeter()

    let sdk = SmartSpectraSDK.shared
    private(set) var log = PulseLog()
    private var clock = PositionClock()
    /// Seconds of measuring, from when the golfer lined up.
    var elapsed: Double { clock.elapsed }
    /// Seconds since the camera came on.
    var waited: Double { clock.waited }
    var hasLinedUp: Bool { clock.hasStarted }
    /// Presage has nothing to correct right now.
    private(set) var isPlaced = false
    private(set) var isRunning = false
    private(set) var problem: String?
    /// What the SDK asked for along the way.
    private(set) var statuses = StatusTally()

    static var apiKey: String? {
        let key = Bundle.main.object(forInfoDictionaryKey: "PresageAPIKey") as? String ?? ""
        return key.isEmpty || key.hasPrefix("paste-") ? nil : key
    }

    private init() {
        sdk.config.apiKey = Self.apiKey ?? ""
        sdk.config.cameraPosition = .front
        sdk.config.requestedMetrics = [.pulseRate]
        sdk.config.imageOutputEnabled = true
        // On by default in the SDK; nothing here needs it.
        sdk.config.enableTelemetry = false
        trace("LOGGING ON")
    }

    var latest: PulseReading? { log.readings.last }

    var hint: String {
        #if targetEnvironment(simulator)
        if Simulated.isOn { return "Simulated pulse, not a real one" }
        #endif
        if isPlaced { return "Good. Stay still." }
        return "Fit the outline. \(sdk.validationStatus?.hint ?? "")"
    }

    /// Measures until `done`, then turns the camera off and clears what the SDK
    /// holds. False when it was cancelled or went wrong; `problem` says which.
    func measure(until done: (PulseLog, Double) -> Bool) async -> Bool {
        log = PulseLog()
        statuses = StatusTally()
        clock = PositionClock()
        isPlaced = false
        problem = nil
        isRunning = true
        defer { isRunning = false }
        #if targetEnvironment(simulator)
        if Simulated.isOn { return await simulate(until: done) }
        #endif
        trace("START")
        let finished = await run(until: done)
        trace("END finished=\(finished) readings=\(log.readings.count) \(problem ?? "")")
        // Also stops, and leaves nothing behind for the next reading to pick up.
        try? await sdk.reset()
        return finished
    }

    private func run(until done: (PulseLog, Double) -> Bool) async -> Bool {
        do {
            try await sdk.start()
        } catch {
            problem = sdk.error?.message ?? error.localizedDescription
            return false
        }
        // Timed from when the camera is measuring, not from the tap.
        let waiting = ContinuousClock.now
        while sdk.processingStatus == .starting {
            if ContinuousClock.now - waiting > .seconds(20) {
                problem = "The camera did not start. Try again."
                return false
            }
            guard await pause() else { return false }
        }
        let began = ContinuousClock.now
        let every = EveryValue(of: { [sdk] in sdk.metrics?.cardio.pulseRate ?? [] }) { [weak self] pulses in
            for pulse in pulses where pulse.timestamp > 0 { self?.take(pulse) }
        }
        every.start()
        defer { every.stop() }
        while !done(log, elapsed) {
            guard await pause() else { return false }
            if sdk.processingStatus != .running {
                problem = sdk.error?.message ?? "Measuring stopped early."
                return false
            }
            let status = sdk.validationStatus
            isPlaced = status?.code == .ok
            // A usable pulse means they are lined up, whatever the status says.
            clock.tick(
                at: (ContinuousClock.now - began) / .seconds(1),
                isPlaced: isPlaced || log.readings.last?.isUsable == true
            )
            if let status { statuses.add(status.hint, isTrouble: status.code != .ok) }
            if Int(waited * 10) % 20 == 0 {
                trace("STATE waited=\(Int(waited)) t=\(Int(elapsed)) readings=\(log.readings.count) \(status?.hint ?? "no status")")
            }
        }
        return true
    }

    private func take(_ pulse: MeasurementWithConfidence) {
        log.add(
            timestamp: pulse.timestamp, at: elapsed, bpm: Double(pulse.value),
            confidence: Double(pulse.confidence), stable: pulse.stable
        )
        trace("READING t=\(Int(elapsed)) bpm=\(Int(pulse.value.rounded())) conf=\(Int(pulse.confidence)) stable=\(pulse.stable) \(sdk.validationStatus?.hint ?? "")")
    }

    /// Only in a build made with the `LOG_READINGS` condition, for working out why a
    /// phone struggles: adds a line to `Library/Caches/readings.log`. No normal build
    /// has it, so a normal build never stores a test reading.
    private func trace(_ line: @autoclosure () -> String) {
        #if LOG_READINGS
        let file = URL.cachesDirectory.appending(path: "readings.log")
        let data = Data("\(Date.now.formatted(date: .omitted, time: .standard)) \(line())\n".utf8)
        if let handle = try? FileHandle(forWritingTo: file) {
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: data)
        } else {
            try? data.write(to: file)
        }
        #endif
    }

    /// Reports whether the reading is still wanted.
    private func pause() async -> Bool {
        try? await Task.sleep(for: .milliseconds(100))
        return !Task.isCancelled
    }

    #if targetEnvironment(simulator)
    /// Five times real speed.
    private func simulate(until done: (PulseLog, Double) -> Bool) async -> Bool {
        while !done(log, elapsed) {
            guard await pause() else { return false }
            isPlaced = waited > 5
            clock.tick(at: waited + 0.5, isPlaced: isPlaced)
            guard hasLinedUp, Int(elapsed * 2) % 2 == 0, !Simulated.noReading else { continue }
            log.add(
                timestamp: Int64(elapsed * 10), at: elapsed, bpm: Simulated.bpm + .random(in: -1...1),
                confidence: elapsed > 11 ? 90 : 10, stable: elapsed > 11
            )
        }
        return true
    }
    #endif
}

#if targetEnvironment(simulator)
/// The simulator has no camera. `-simulatedPulse 70` stands one in, and
/// `-autoplay MMX` taps made, made, missed. Neither exists in a phone build.
@MainActor
enum Simulated {
    static let isOn = UserDefaults.standard.double(forKey: "simulatedPulse") > 0
    static var bpm = UserDefaults.standard.double(forKey: "simulatedPulse")
    static var noReading = false
    static var taps = Array(UserDefaults.standard.string(forKey: "autoplay") ?? "")
}
#endif
