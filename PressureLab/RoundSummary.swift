import Charts
import PressureCore
import SwiftUI

struct RoundSummary: View {
    let round: Round
    /// Set for the round just finished, nil for an old one.
    let game: Game?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Best streak: \(round.bestStreak)")
                        .font(.system(size: 42, weight: .heavy, design: .rounded))
                    Text("^[\(round.putts.count) putt](inflect: true), \(round.putts.count(where: \.made)) made")
                        .font(.title3)
                }
                skill("Consistency", "Can you repeat a good stroke?") {
                    fact("Best streak", "\(round.bestStreak)")
                    fact("Resets earned", "\(round.resets.count)")
                }
                skill("Routine", "Can you rebuild your setup after stepping away?") {
                    fact("First putt after a Reset", made(round.afterReset))
                    fact("All other putts", made(round.otherPutts))
                }
                skill("Composure", "What does your pulse do as the stakes grow?") {
                    if round.readings.count(where: { $0.bpm != nil }) > 1 { chart }
                    if let calm = round.calmBPM { fact("Calm", "\(Int(calm.rounded()))") }
                    ForEach(Array(round.readings.enumerated()), id: \.offset) { _, reading in
                        fact("Streak \(reading.streak)", round.describe(reading.bpm))
                    }
                    if round.readings.isEmpty { Text("Make five in a row to earn a Reset and a reading.") }
                }
                nerves
                WatchComparison(round: round)
                Text("Walking and bending raise your pulse too, not only nerves. A few Resets show what happened today, not what pressure always does.")
                    .font(.footnote).opacity(0.75)
                if let game {
                    if let problem = game.saveProblem { Text(problem).foregroundStyle(Look.hot) }
                    Button("Done") { game.goHome() }.buttonStyle(BigButton())
                }
            }
            .padding()
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .foregroundStyle(Look.cream)
        .background(Look.green.ignoresSafeArea())
    }

    private var chart: some View {
        Chart {
            if let calm = round.calmBPM {
                RuleMark(y: .value("Calm", calm))
                    .foregroundStyle(Look.cream.opacity(0.6))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    .annotation(position: .bottom, alignment: .leading) { Text("Calm").font(.caption) }
            }
            ForEach(Array(round.readings.enumerated()), id: \.offset) { i, reading in
                if let bpm = reading.bpm {
                    PointMark(x: .value("Reading", i + 1), y: .value("Pulse", bpm))
                        .foregroundStyle(Look.color(round.pace(at: bpm)))
                        .symbolSize(90)
                }
            }
        }
        .chartXScale(domain: 0...(round.readings.count + 1))
        .chartXAxis {
            AxisMarks(values: Array(1...round.readings.count)) { mark in
                if let i = mark.as(Int.self) { AxisValueLabel("\(round.readings[i - 1].streak)") }
            }
        }
        .chartXAxisLabel("Streak at each reading")
        .chartYScale(domain: .automatic(includesZero: false))
        .frame(height: 200)
    }

    private func skill(_ name: String, _ question: String, @ViewBuilder _ facts: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(name).font(.title2.bold())
            Text(question).font(.subheadline).opacity(0.75)
            facts()
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Look.panel, in: .rect(cornerRadius: 18))
    }

    @ViewBuilder private var nerves: some View {
        if let game {
            VStack(alignment: .leading, spacing: 8) {
                Text("How nervous did you feel?").font(.headline)
                HStack(spacing: 8) {
                    ForEach(1...5, id: \.self) { n in
                        Button("\(n)") { game.rate(n) }
                            .buttonStyle(BigButton(color: round.nerves == n ? Look.hot : Look.cream.opacity(0.8), height: 52))
                            .accessibilityAddTraits(round.nerves == n ? .isSelected : [])
                    }
                }
                HStack { Text("Not at all"); Spacer(); Text("Very") }.font(.subheadline)
            }
        } else if let nerves = round.nerves {
            fact("Nerves, by your own rating", "\(nerves) of 5")
        }
    }

    private func made(_ tally: Tally) -> String {
        tally.total == 0 ? "None yet" : "\(tally.made) of \(tally.total)"
    }

    private func fact(_ name: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(name)
            Spacer()
            Text(value).bold().multilineTextAlignment(.trailing)
        }
        .font(.title3)
        .accessibilityElement(children: .combine)
    }
}
