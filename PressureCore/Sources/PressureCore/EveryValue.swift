import Foundation
import Observation

/// Hands over every value an observable property takes, including one that is
/// replaced at once. The SDK's `metrics` holds only what is new since the last
/// update, so a pulse is gone as soon as the next payload lands.
@MainActor
public final class EveryValue<Value> {
    private let read: @MainActor () -> Value
    private let receive: @MainActor (Value) -> Void
    private var isOn = false

    public init(of read: @escaping @MainActor () -> Value, receive: @escaping @MainActor (Value) -> Void) {
        self.read = read
        self.receive = receive
    }

    public func start() {
        guard !isOn else { return }
        isOn = true
        watch()
    }

    /// Takes the value still there, then stops.
    public func stop() {
        guard isOn else { return }
        isOn = false
        receive(read())
    }

    private func watch() {
        withObservationTracking { _ = read() } onChange: { [weak self] in
            // Called just before the change, on the main thread, so this takes
            // the value on its way out.
            MainActor.assumeIsolated {
                guard let self, self.isOn else { return }
                self.receive(self.read())
                self.watch()
            }
        }
    }
}
