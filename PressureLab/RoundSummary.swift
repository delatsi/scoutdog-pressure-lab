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
                    Text(round.isWon ? "10 in a row!" : "Best streak: \(round.bestStreak)")
                        .font(.system(size: 42, weight: .heavy, design: .rounded))
                        .foregroundStyle(round.isWon ? Look.calm : Look.cream)
                    Text("^[\(round.putts.count) putt](inflect: true), \(round.putts.count(where: \.made)) made")
                        .font(.title3)
                }
                if round.highestPulsePutt != nil { chart }
                VStack(spacing: 10) {
                    if round.calmBPM != nil {
                        fact("Made when calm", tally(.calm))
                        fact("Made when elevated", tally(.elevated))
                    }
                    if round.tally(.unknown).total > 0 {
                        fact(round.calmBPM == nil ? "Made" : "Made with no reading", tally(.unknown))
                    }
                    if let i = round.highestPulsePutt {
                        fact("Highest pulse", round.describe(round.putts[i].bpm))
                        fact("That putt", "\(round.putts[i].made ? "Made" : "Missed"), \(round.putts[i].stake) at stake")
                    }
                }
                nerves
                WatchComparison(round: round)
                Text("Elevated means \(Round.elevatedBPM) or more beats above your calm pulse. Walking and bending raise it too, not only nerves.")
                    .font(.footnote).opacity(0.75)
                if let game {
                    if let problem = game.saveProblem { Text(problem).foregroundStyle(Look.hot) }
                    Button("Done") { game.goHome() }.buttonStyle(BigButton())
                    if round.isWon {
                        Button("Undo last putt") { game.undo() }.frame(maxWidth: .infinity).padding(8)
                    }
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
        VStack(alignment: .leading, spacing: 8) {
            Text("Pulse before each putt").font(.headline)
            Chart {
                if let calm = round.calmBPM {
                    RuleMark(y: .value("Calm", calm))
                        .foregroundStyle(Look.cream.opacity(0.6))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .annotation(position: .bottom, alignment: .leading) { Text("Calm").font(.caption) }
                }
                ForEach(Array(round.putts.enumerated()), id: \.offset) { i, putt in
                    if let bpm = putt.bpm {
                        PointMark(x: .value("Putt", i + 1), y: .value("Pulse", bpm))
                            .foregroundStyle(by: .value("Result", putt.made ? "Made" : "Missed"))
                            .symbol(by: .value("Result", putt.made ? "Made" : "Missed"))
                            .symbolSize(90)
                    }
                }
            }
            .chartForegroundStyleScale(["Made": Look.calm, "Missed": Look.hot])
            .chartSymbolScale(["Made": BasicChartSymbolShape.circle, "Missed": BasicChartSymbolShape.cross])
            .chartXScale(domain: 0...(round.putts.count + 1))
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 6)) { mark in
                    if let putt = mark.as(Int.self), (1...round.putts.count).contains(putt) { AxisValueLabel("\(putt)") }
                }
            }
            .chartYScale(domain: .automatic(includesZero: false))
            .frame(height: 220)
        }
        .padding()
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

    private func tally(_ pace: Pace) -> String {
        let tally = round.tally(pace)
        return tally.total == 0 ? "No putts" : "\(tally.made) of \(tally.total)"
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
