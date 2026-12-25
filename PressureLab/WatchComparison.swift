import PressureCore
import SwiftUI

/// Camera against Apple Watch, reading by reading, once the golfer asks.
struct WatchComparison: View {
    let round: Round
    @State private var matches: [WatchMatch]?
    @State private var isLoading = false
    @State private var problem: String?

    var body: some View {
        if WatchHealth.isAvailable, let time = round.readingTimes {
            VStack(alignment: .leading, spacing: 10) {
                Text("Check against Apple Watch").font(.headline)
                if let matches, !matches.isEmpty {
                    ForEach(matches) { match in
                        HStack {
                            Text(match.streak.map { "Streak \($0)" } ?? "Calm")
                            Spacer()
                            Text("Camera \(Int(match.camera.rounded())), watch \(Int(match.watch.rounded()))").bold()
                        }
                        .accessibilityElement(children: .combine)
                    }
                } else {
                    Text(problem ?? "Reads your watch's heart rate from Health for this round. It is shown here and not saved.")
                        .font(.subheadline)
                    Button(isLoading ? "Looking" : "Compare") { Task { await compare(time) } }
                        .buttonStyle(BigButton(color: Look.cream.opacity(0.85), height: 52))
                        .disabled(isLoading)
                }
            }
            .padding()
            .background(Look.panel, in: .rect(cornerRadius: 18))
        }
    }

    private func compare(_ time: DateInterval) async {
        isLoading = true
        defer { isLoading = false }
        do {
            let found = round.matches(in: try await WatchHealth.pulses(in: time))
            matches = found
            problem = found.isEmpty ? WatchHealth.emptyMessage : nil
        } catch {
            problem = "Health could not be read. \(error.localizedDescription)"
        }
    }
}
