import PressureCore
import SwiftUI

struct HomeView: View {
    let game: Game
    @State private var confirmsDelete = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("ScoutDog\nPressure Lab").font(.system(size: 42, weight: .heavy, design: .rounded))
                            .fixedSize(horizontal: false, vertical: true)
                        Text("Make five putts in a row. Then step away, face the camera, walk back and do it again. Miss one and you're back to zero.")
                            .font(.title3)
                        Button("Start") { game.start() }
                            .buttonStyle(BigButton(color: Look.calm))
                            .disabled(PulseMeter.apiKey == nil)
                        if PulseMeter.apiKey == nil {
                            Text("No Presage key. Put it in Secrets.xcconfig and build again.").foregroundStyle(Look.hot)
                        }
                        if let problem = game.saveProblem { Text(problem).foregroundStyle(Look.hot) }
                    }
                    .padding(.vertical, 8)
                } footer: {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Start turns on the front camera to estimate your pulse, now and at each Reset. It is off while you putt. No video is saved. Scores and pulse numbers stay on this phone until you delete them. For fun and general wellness, not medical use.")
                        Text("The pulse reading uses Presage's SmartSpectra, which contacts Presage to check this app's key and report usage. For adults 18 and over.")
                        Link("Presage privacy policy", destination: URL(string: "https://api.physiology.presagetech.com/privacypolicy")!)
                            .font(.footnote.bold())
                    }
                }
                .listRowBackground(Look.panel)

                if !game.history.isEmpty {
                    Section("Your rounds") {
                        ForEach(game.history) { round in
                            NavigationLink {
                                RoundSummary(round: round, game: nil)
                            } label: { row(round) }
                        }
                        .onDelete { $0.map { game.history[$0].id }.forEach(game.delete) }
                    }
                    .listRowBackground(Look.panel)
                }

                Section {
                    NavigationLink("Test the camera") { PulseTestView() }
                    if !game.history.isEmpty || game.saveProblem != nil {
                        Button("Delete all rounds", role: .destructive) { confirmsDelete = true }
                    }
                }
                .listRowBackground(Look.panel)
            }
            .scrollContentBackground(.hidden)
            .background(Look.green)
            .foregroundStyle(Look.cream)
            .confirmationDialog("Delete every saved round?", isPresented: $confirmsDelete, titleVisibility: .visible) {
                Button("Delete all rounds", role: .destructive) { game.deleteAll() }
            }
        }
    }

    private func row(_ round: Round) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Best streak \(round.bestStreak)").font(.headline)
            Text("\(round.date.formatted(date: .abbreviated, time: .shortened)), ^[\(round.putts.count) putt](inflect: true)")
                .font(.subheadline).opacity(0.75)
        }
    }
}
