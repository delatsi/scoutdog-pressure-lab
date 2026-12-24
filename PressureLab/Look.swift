import PressureCore
import SwiftUI

enum Look {
    static let green = Color(red: 0.04, green: 0.13, blue: 0.09)
    static let panel = Color(red: 0.08, green: 0.21, blue: 0.15)
    static let cream = Color(red: 0.97, green: 0.95, blue: 0.88)
    static let calm = Color(red: 0.42, green: 0.87, blue: 0.60)
    static let hot = Color(red: 1.0, green: 0.52, blue: 0.27)

    static func color(_ pace: Pace) -> Color {
        switch pace {
        case .calm: calm
        case .elevated: hot
        case .unknown: cream
        }
    }
}

/// Fills the width, and big enough to hit without looking closely.
struct BigButton: ButtonStyle {
    var color = Look.cream
    var height: CGFloat = 64

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.title2.bold())
            .multilineTextAlignment(.center)
            .foregroundStyle(Look.green)
            .frame(maxWidth: .infinity, minHeight: height)
            .background(color.opacity(configuration.isPressed ? 0.7 : 1), in: .rect(cornerRadius: 18))
    }
}

/// Ten cups, filled as the streak grows.
struct StreakDots: View {
    let streak: Int

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<Round.target, id: \.self) { i in
                Circle()
                    .fill(i < streak ? Look.calm : .clear)
                    .overlay(Circle().strokeBorder(Look.cream.opacity(i < streak ? 0 : 0.4), lineWidth: 2))
                    .frame(maxWidth: 26)
            }
        }
        .frame(height: 26)
        .accessibilityElement()
        .accessibilityLabel("\(streak) of \(Round.target) in a row")
    }
}

extension Round {
    /// "84, up 13", as the golfer reads it.
    func describe(_ bpm: Double?) -> String {
        guard let bpm else { return "No reading" }
        let shown = "\(Int(bpm.rounded()))"
        guard let change = change(at: bpm) else { return shown }
        return change == 0 ? "\(shown), same as calm" : "\(shown), \(change > 0 ? "up" : "down") \(abs(change))"
    }
}
