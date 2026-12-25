import PressureCore
import SwiftUI

struct GameView: View {
    @State private var game = Game()
    @State private var confirmsEnd = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            switch game.step {
            case .home: HomeView(game: game)
            case .summary: RoundSummary(round: game.round, game: game)
            default: playing
            }
        }
        .tint(Look.calm)
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { game.pause() }
        }
        .onChange(of: game.step, initial: true) { _, step in
            // The phone sits on a stand between putts and must not lock.
            UIApplication.shared.isIdleTimerDisabled = step != .home && step != .summary
        }
        #if targetEnvironment(simulator)
        .task(id: game.step) { await autoplay() }
        #endif
    }

    private var playing: some View {
        GeometryReader { space in
            // A phone on its side, or a folding one opened: camera and words side by side.
            let isWide = space.size.width > space.size.height
            let camera = isWide ? min(620, space.size.height - 32) : min(460, space.size.height * 0.54)
            ScrollView {
                VStack(spacing: 14) {
                    switch game.step {
                    case .calm: calm(camera, isWide)
                    case .calmDone: calmDone
                    case .reading: reading(camera, isWide)
                    case .putting(let bpm): putting(bpm, isWide)
                    default: EmptyView()
                    }
                    if let problem = game.saveProblem { Text(problem).foregroundStyle(Look.hot) }
                }
                .foregroundStyle(Look.cream)
                .multilineTextAlignment(.center)
                .padding()
                .frame(maxWidth: isWide ? 1100 : 560)
                .frame(maxWidth: .infinity, minHeight: space.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(Look.green.ignoresSafeArea())
    }

    /// Top, camera, bottom in a column, or the camera beside the other two.
    @ViewBuilder private func arranged(
        _ isWide: Bool, @ViewBuilder top: () -> some View, @ViewBuilder camera: () -> some View,
        @ViewBuilder bottom: () -> some View
    ) -> some View {
        if isWide {
            HStack(spacing: 28) {
                camera().frame(maxWidth: .infinity)
                VStack(spacing: 14) { top(); bottom() }.frame(maxWidth: .infinity)
            }
        } else {
            top()
            camera()
            bottom()
        }
    }

    // MARK: Calm reading

    @ViewBuilder private func calm(_ height: CGFloat, _ isWide: Bool) -> some View {
        if game.calmFailed {
            Text("Find your calm").font(.largeTitle.bold())
            Text(game.meter.problem ?? "The camera could not get a steady pulse. Face a bright, even light, take off a hat or glasses, and stay still.")
                .font(.title3)
            Button("Try again") { game.start() }.buttonStyle(BigButton())
            Button("Play without a calm reading") { game.playWithoutCalm() }.padding(8)
            Button("Cancel") { game.goHome() }.padding(8)
        } else {
            arranged(isWide) {
                Text("Find your calm").font(.largeTitle.bold())
                Text("Fit your head and shoulders to the outline, then stay still.").font(.title3)
            } camera: {
                CameraPanel(game: game, pace: .unknown, height: height, isWide: isWide)
            } bottom: {
                Text(calmProgress).font(.title2.bold()).monospacedDigit()
                if game.waited >= Game.skipSeconds {
                    Button("Play without a calm reading") { game.playWithoutCalm() }.padding(8)
                }
                Button("Cancel") { game.goHome() }.padding(8)
            }
        }
    }

    private var calmProgress: String {
        guard game.hasLinedUp else { return "Starts when you're lined up" }
        return game.calmProgress == 0
            ? "Looking for your pulse. It can take 30 seconds."
            : "\(game.calmProgress) of \(PulseLog.calmReadings) good readings"
    }

    @ViewBuilder private var calmDone: some View {
        Text("Your calm pulse").font(.title2)
        Text(game.round.describe(game.round.calmBPM).prefix { $0 != "," })
            .font(.system(size: 120, weight: .heavy, design: .rounded)).foregroundStyle(Look.calm)
        Text("Make \(Round.target) in a row. Miss one and you start again.").font(.title3)
        Button("Start putt 1") { game.readPulse() }.buttonStyle(BigButton())
        Button("Cancel") { game.goHome() }.padding(8)
    }

    // MARK: Before a putt

    private func reading(_ height: CGFloat, _ isWide: Bool) -> some View {
        arranged(isWide) {
            lastPutt
            stakes
        } camera: {
            CameraPanel(game: game, pace: game.livePulse.map { $0.isUsable ? game.round.pace(at: $0.bpm) : .unknown } ?? .unknown, height: height, isWide: isWide)
        } bottom: {
            if !game.isMeasuring {
                if let problem = game.meter.problem { Text(problem) }
                Button("Read my pulse") { game.readPulse() }.buttonStyle(BigButton())
            }
            if game.canSkip {
                Button("Putt without a reading") { game.skipReading() }
                    .buttonStyle(BigButton(color: Look.cream.opacity(0.85), height: 52))
            }
            roundControls
        }
    }

    @ViewBuilder private var lastPutt: some View {
        if let last = game.round.putts.last {
            Text(last.made ? "MADE IT" : last.stake > 0 ? "MISSED. BACK TO ZERO." : "MISSED. GO AGAIN.")
                .font(.headline)
                .foregroundStyle(last.made ? Look.calm : Look.hot)
        }
    }

    // MARK: The putt

    private func putting(_ bpm: Double?, _ isWide: Bool) -> some View {
        arranged(isWide) {
            EmptyView()
        } camera: {
            VStack(spacing: 14) {
                stakes
                number(bpm, isWide)
            }
        } bottom: {
            Text("Go putt. Then tap what happened.").font(.title3)
            HStack(spacing: 14) {
                Button("MISSED") { game.record(made: false) }.buttonStyle(BigButton(color: Look.hot, height: 130))
                Button("MADE") { game.record(made: true) }.buttonStyle(BigButton(color: Look.calm, height: 130))
            }
            roundControls
        }
    }

    private func number(_ bpm: Double?, _ isWide: Bool) -> some View {
        VStack(spacing: 0) {
            Text(bpm.map { "\(Int($0.rounded()))" } ?? "--")
                .font(.system(size: isWide ? 96 : 120, weight: .heavy, design: .rounded))
                .monospacedDigit()
            Text(paceText(bpm)).font(.title.bold())
        }
        .foregroundStyle(Look.color(game.round.pace(at: bpm)))
        .accessibilityElement(children: .combine)
    }

    private func paceText(_ bpm: Double?) -> String {
        guard bpm != nil else { return "No reading" }
        guard let change = game.round.change(at: bpm) else { return "Beats a minute" }
        let word = game.round.pace(at: bpm) == .elevated ? "Elevated" : "Calm"
        return change == 0 ? word : "\(word), \(change > 0 ? "up" : "down") \(abs(change))"
    }

    private var stakes: some View {
        VStack(spacing: 10) {
            Text("Putt \(game.round.puttNumber) of \(Round.target)")
                .font(.system(size: 44, weight: .heavy, design: .rounded))
            Text(game.round.stakes).font(.title2.bold())
            StreakDots(streak: game.round.streak)
        }
    }

    private var roundControls: some View {
        HStack {
            if !game.round.putts.isEmpty { Button("Undo last putt") { game.undo() }.padding(8) }
            Spacer()
            Button("End round") { game.round.putts.isEmpty ? game.end() : (confirmsEnd = true) }.padding(8)
        }
        .confirmationDialog("End this round?", isPresented: $confirmsEnd, titleVisibility: .visible) {
            Button("End round") { game.end() }
        }
    }

    #if targetEnvironment(simulator)
    private func autoplay() async {
        guard let tap = Simulated.taps.first else { return }
        try? await Task.sleep(for: .milliseconds(600))
        guard !Task.isCancelled else { return }
        switch game.step {
        case .home: game.start()
        case .calmDone:
            Simulated.bpm += 3
            game.readPulse()
        case .putting:
            Simulated.taps.removeFirst()
            Simulated.bpm += tap == "M" ? 3 : -6
            Simulated.noReading = Simulated.taps.first == "S"
            if tap == "E" { game.end() } else { game.record(made: tap == "M") }
        default: break
        }
    }
    #endif
}

/// The camera with its outline, and the pulse under it.
struct CameraPanel: View {
    let game: Game
    let pace: Pace
    let height: CGFloat
    var isWide = false

    var body: some View {
        VStack(spacing: 6) {
            FramedCamera(meter: game.meter, isOn: game.isLive, isWide: isWide)
            HStack(spacing: 14) {
                Text(pulse).font(.system(size: 56, weight: .bold, design: .rounded)).monospacedDigit()
                    .foregroundStyle(Look.color(pace))
                Text(status).font(.headline).multilineTextAlignment(.leading)
            }
            .frame(minHeight: 64)
        }
        .frame(height: height)
    }

    private var status: String {
        guard game.isMeasuring else { return "Camera off" }
        guard game.isLive else { return "Getting ready" }
        return game.meter.hint
    }

    /// Only readings good enough to use.
    private var pulse: String {
        guard let latest = game.livePulse, latest.isUsable, latest.seconds >= Double(PulseLog.warmUpSeconds)
        else { return "--" }
        return "\(Int(latest.bpm.rounded()))"
    }
}
