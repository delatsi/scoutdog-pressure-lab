import Foundation
import Observation
import PressureCore
import SmartSpectra

/// Where the golfer and the phone are, which is what is being tested.
enum Position: String, CaseIterable, Identifiable {
    case facing = "Facing phone"
    case overBall = "Over the ball"
    case floor = "Phone on floor"

    var id: Self { self }

    var instruction: String {
        switch self {
        case .facing: "Phone on a stand. Stand at putting distance and look at it."
        case .overBall: "Phone on a stand in front of you. Take your putting stance and look down at the ball."
        case .floor: "Phone just past the ball, screen up, tilted at your face. Take your putting stance."
        }
    }
}

struct TestRun: Identifiable {
    let id = UUID()
    let position: Position
    let result: PulseResult
    var watchBPM: Double?
}

/// Runs one timed pulse test at a time. Results stay in memory only.
@MainActor @Observable
final class PulseTest {
    static let seconds = 45

    let sdk = SmartSpectraSDK.shared
    private(set) var runs: [TestRun] = []
    private(set) var elapsed = 0.0
    private(set) var isRunning = false
    private(set) var problem: String?
    private var log = PulseLog()
    private var work: Task<Void, Never>?

    static var apiKey: String? {
        let key = Bundle.main.object(forInfoDictionaryKey: "PresageAPIKey") as? String ?? ""
        return key.isEmpty || key.hasPrefix("paste-") ? nil : key
    }

    init() {
        sdk.config.apiKey = Self.apiKey ?? ""
        sdk.config.cameraPosition = .front
        sdk.config.requestedMetrics = [.pulseRate]
        sdk.config.imageOutputEnabled = true
        // On by default in the SDK; nothing here needs it.
        sdk.config.enableTelemetry = false
    }

    var latest: PulseReading? { log.readings.last }

    func start(_ position: Position) {
        guard !isRunning else { return }
        isRunning = true
        problem = nil
        elapsed = 0
        log = PulseLog()
        work = Task {
            await run(position)
            if sdk.processingStatus != .idle { try? await sdk.stop() }
            isRunning = false
        }
    }

    /// Ends early, without a result.
    func cancel() { work?.cancel() }

    func setWatch(_ bpm: Double?, for id: TestRun.ID) {
        guard let index = runs.firstIndex(where: { $0.id == id }) else { return }
        runs[index].watchBPM = bpm
    }

    private func run(_ position: Position) async {
        do {
            try await sdk.start()
        } catch {
            problem = sdk.error?.message ?? error.localizedDescription
            return
        }
        // Timed from when the camera is measuring, not from the tap.
        let waiting = ContinuousClock.now
        while sdk.processingStatus == .starting {
            if ContinuousClock.now - waiting > .seconds(20) {
                problem = "The camera did not start. Try again."
                return
            }
            guard await pause() else { return }
        }
        let began = ContinuousClock.now
        while elapsed < Double(Self.seconds) {
            guard await pause() else { return }
            if sdk.processingStatus != .running {
                problem = sdk.error?.message ?? "Measuring stopped early."
                return
            }
            let time = ContinuousClock.now - began
            elapsed = Double(time.components.seconds) + Double(time.components.attoseconds) / 1e18
            for pulse in sdk.metrics?.cardio.pulseRate ?? [] where pulse.timestamp > 0 {
                log.add(
                    timestamp: pulse.timestamp, at: elapsed, bpm: Double(pulse.value),
                    confidence: Double(pulse.confidence), stable: pulse.stable
                )
            }
        }
        runs.insert(TestRun(position: position, result: log.result(seconds: Self.seconds)), at: 0)
    }

    /// Reports whether the test is still wanted.
    private func pause() async -> Bool {
        try? await Task.sleep(for: .milliseconds(100))
        return !Task.isCancelled
    }
}
