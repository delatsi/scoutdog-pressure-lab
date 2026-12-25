import Foundation
import HealthKit
import PressureCore

/// Reads what an Apple Watch recorded, only when the golfer asks to compare.
/// Nothing read here is saved.
enum WatchHealth {
    static var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    static let emptyMessage = "No Apple Watch pulse for that time. Start a workout on the watch before you play, wait a few minutes for it to reach this phone, and check that Pressure Lab may read heart rate in the Health app."

    static func pulses(in time: DateInterval) async throws -> [WatchPulse] {
        let store = HKHealthStore()
        let heartRate = HKQuantityType(.heartRate)
        try await store.requestAuthorization(toShare: [], read: [heartRate])
        // A workout's readings are stored as one series, so ask for each value in it.
        let query = HKQuantitySeriesSampleQueryDescriptor(
            predicate: .quantitySample(
                type: heartRate, predicate: HKQuery.predicateForSamples(withStart: time.start, end: time.end)
            ),
            options: .includeSample
        )
        var pulses: [WatchPulse] = []
        for try await result in query.results(for: store) {
            let isWatch = result.sample?.sourceRevision.productType?.hasPrefix("Watch") == true
            guard isWatch, time.contains(result.dateInterval.start) else { continue }
            pulses.append(WatchPulse(
                date: result.dateInterval.start,
                bpm: result.quantity.doubleValue(for: .count().unitDivided(by: .minute()))
            ))
        }
        return pulses
    }
}
