import SwiftUI

/// Head and shoulders, where Presage's framing guide puts them. In a wide picture
/// it keeps its upright shape, in the middle.
struct GolferOutline: Shape {
    func path(in full: CGRect) -> Path {
        let width = min(full.width, full.height * 0.75)
        let rect = CGRect(x: full.midX - width / 2, y: full.minY, width: width, height: full.height)
        let w = rect.width, h = rect.height
        func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * w, y: rect.minY + y * h) }
        let headHeight = min(0.34 * w * 1.32, 0.36 * h)
        let chin = 0.36 + headHeight / h / 2
        var path = Path(ellipseIn: CGRect(
            x: rect.midX - 0.17 * w, y: rect.minY + 0.36 * h - headHeight / 2, width: 0.34 * w, height: headHeight
        ))
        var body = Path()
        body.move(to: at(0.06, 1))
        body.addCurve(to: at(0.40, chin + 0.06), control1: at(0.07, chin + 0.12), control2: at(0.36, chin + 0.13))
        body.addLine(to: at(0.40, chin - 0.03))
        body.addLine(to: at(0.60, chin - 0.03))
        body.addLine(to: at(0.60, chin + 0.06))
        body.addCurve(to: at(0.94, 1), control1: at(0.64, chin + 0.13), control2: at(0.93, chin + 0.12))
        body.closeSubpath()
        path = path.union(body)
        return path
    }
}

/// The camera picture with an outline to stand in. Green once Presage is happy.
struct FramedCamera: View {
    let meter: PulseMeter
    let isOn: Bool
    var showsOutline = true
    var isWide = false

    var body: some View {
        picture
            .overlay {
                if showsOutline {
                    ZStack {
                        // Everything outside the outline, dimmed.
                        Rectangle().subtracting(GolferOutline()).fill(.black.opacity(isPlaced ? 0.15 : 0.45))
                        GolferOutline().stroke(isPlaced ? Look.calm : Look.cream, lineWidth: isPlaced ? 5 : 3)
                    }
                    .accessibilityHidden(true)
                }
            }
            .clipShape(.rect(cornerRadius: 14))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var isPlaced: Bool { isOn && meter.isPlaced }

    @ViewBuilder private var picture: some View {
        if isOn, let image = meter.sdk.imageOutput {
            Image(uiImage: image).resizable().scaledToFit().accessibilityHidden(true)
        } else {
            Look.panel.aspectRatio(isWide ? 4 / 3 : 3 / 4, contentMode: .fit)
        }
    }
}
