import PressureCore
import SwiftUI

struct PulseTestView: View {
    @State private var test = PulseTest()
    @State private var position = Position.facing
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.verticalSizeClass) private var height

    var body: some View {
        List {
            Section {
                preview
                Picker("Position", selection: $position) {
                    ForEach(Position.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .disabled(test.isRunning)
                Text(position.instruction).font(.subheadline)
                Button(test.isRunning ? "Cancel" : "Start \(PulseTest.seconds)-second test") {
                    test.isRunning ? test.cancel() : test.start(position)
                }
                .font(.headline)
                .disabled(PulseMeter.apiKey == nil)
                if PulseMeter.apiKey == nil {
                    Text("No Presage key. Put it in Secrets.xcconfig and build again.").foregroundStyle(.red)
                }
                if let problem = test.meter.problem { Text(problem).foregroundStyle(.red) }
            } footer: {
                Text("Starting turns on the front camera to estimate your pulse. The app saves no video and no readings; results go when you close it. For general wellness only, not medical use.")
            }
            if !test.runs.isEmpty {
                Section("Results") {
                    ForEach(test.runs) { run in
                        RunRow(run: run) { test.setWatch($0, for: run.id) }
                    }
                }
            }
        }
        .navigationTitle("Pulse test")
        .scrollDismissesKeyboard(.interactively)
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { test.cancel() }
        }
        .onDisappear { test.cancel() }
        .onChange(of: test.isRunning) { _, running in
            UIApplication.shared.isIdleTimerDisabled = running
        }
    }

    private var preview: some View {
        VStack(spacing: 6) {
            FramedCamera(meter: test.meter, isOn: test.isRunning, showsOutline: position == .facing)
            HStack(spacing: 14) {
                Text(pulseText)
                    .font(.system(size: 56, weight: .bold, design: .rounded))
                    .foregroundStyle(test.meter.latest?.isUsable == true ? Look.calm : Look.cream)
                    .monospacedDigit()
                Text(statusText).font(.headline)
            }
            .frame(minHeight: 64)
        }
        .frame(maxWidth: .infinity)
        .frame(height: height == .compact ? 270 : 400)
    }

    private var pulseText: String {
        guard test.isRunning, let latest = test.meter.latest, latest.confidence > 0 else { return "--" }
        return "\(Int(latest.bpm.rounded()))"
    }

    private var statusText: String {
        guard test.isRunning else { return "Ready" }
        guard test.meter.hasLinedUp else { return test.meter.hint }
        let left = max(0, PulseTest.seconds - Int(test.meter.elapsed))
        return "\(left) s left. \(test.meter.hint)"
    }
}

private struct RunRow: View {
    let run: TestRun
    let setWatch: (Double?) -> Void
    @State private var watch = ""
    @State private var watchProblem: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(run.position.rawValue).font(.headline)
                Spacer()
                Text(verdict.text).foregroundStyle(verdict.color).font(.subheadline.bold())
            }
            Text(detail).font(.subheadline).foregroundStyle(.secondary)
            ForEach(run.troubles.prefix(3), id: \.hint) { trouble in
                Text("\(Int((trouble.share * 100).rounded()))% of the time: \(trouble.hint)").font(.subheadline)
            }
            HStack {
                Text("Apple Watch said")
                TextField("BPM", text: $watch)
                    .keyboardType(.numberPad)
                    .onChange(of: watch) { _, text in setWatch(Double(text)) }
            }
            .font(.subheadline)
            if WatchHealth.isAvailable {
                Button("Get it from Health") { Task { await askWatch() } }.font(.subheadline).buttonStyle(.borderless)
            }
            if let watchProblem { Text(watchProblem).font(.footnote).foregroundStyle(.secondary) }
        }
    }

    private func askWatch() async {
        do {
            let median = try await WatchHealth.pulses(in: run.time).medianBPM
            if let median { watch = "\(Int(median.rounded()))" }
            watchProblem = median == nil ? WatchHealth.emptyMessage : nil
        } catch {
            watchProblem = "Health could not be read. \(error.localizedDescription)"
        }
    }

    private var detail: String {
        let result = run.result
        guard let median = result.medianBPM, let low = result.lowBPM, let high = result.highBPM,
              let first = result.firstUsableSeconds else { return "No usable pulse." }
        return "\(Int(median.rounded())) BPM (\(Int(low.rounded()))–\(Int(high.rounded()))). "
            + "Steady \(Int((result.coverage * 100).rounded()))% of the time, first at \(Int(first)) s."
    }

    private var verdict: (text: String, color: Color) {
        switch run.result.verdict(watchBPM: run.watchBPM) {
        case .noReading: ("NO READING", .red)
        case .patchy: ("PATCHY", .orange)
        case .steadyUnchecked: ("STEADY, UNCHECKED", .secondary)
        case .disagrees: ("STEADY BUT WRONG", .red)
        case .works: ("WORKS", .green)
        }
    }
}
