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
    /// Seconds since the camera began measuring.
    private(set) var elapsed = 0.0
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
    }

    var latest: PulseReading? { log.readings.last }

    var hint: String {
        #if targetEnvironment(simulator)
        if Simulated.isOn { return "Simulated pulse, not a real one" }
        #endif
        return sdk.validationStatus?.hint ?? "Getting ready"
    }

    /// Measures until `done`, then turns the camera off and clears what the SDK
    /// holds. False when it was cancelled or went wrong; `problem` says which.
    func measure(until done: (PulseLog, Double) -> Bool) async -> Bool {
        log = PulseLog()
        statuses = StatusTally()
        elapsed = 0
        problem = nil
        isRunning = true
        defer { isRunning = false }
        #if targetEnvironment(simulator)
        if Simulated.isOn { return await simulate(until: done) }
        #endif
        let finished = await run(until: done)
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
        while !done(log, elapsed) {
            guard await pause() else { return false }
            if sdk.processingStatus != .running {
                problem = sdk.error?.message ?? "Measuring stopped early."
                return false
            }
            elapsed = (ContinuousClock.now - began) / .seconds(1)
            let status = sdk.validationStatus
            if let status { statuses.add(status.hint, isTrouble: status.code != .ok) }
            let before = log.readings.count
            for pulse in sdk.metrics?.cardio.pulseRate ?? [] where pulse.timestamp > 0 {
                log.add(
                    timestamp: pulse.timestamp, at: elapsed, bpm: Double(pulse.value),
                    confidence: Double(pulse.confidence), stable: pulse.stable
                )
            }
            #if DEBUG
            // `-logReadings YES` prints to a connected Mac. Nothing is stored.
            if UserDefaults.standard.bool(forKey: "logReadings"), log.readings.count > before, let r = log.readings.last {
                print("READING t=\(Int(elapsed * 10)) bpm=\(Int(r.bpm)) conf=\(Int(r.confidence)) stable=\(r.stable) status=\(status.map { "\($0.code)" } ?? "none")")
                fflush(stdout)
            }
            #endif
        }
        return true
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
            elapsed += 0.5
            guard Int(elapsed * 2) % 2 == 0, !Simulated.noReading else { continue }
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
