import SwiftUI

/// Interactive draggable & rotatable drafting ruler overlay with degree detent snapping (0°, 45°, 90°).
struct RulerState: Equatable {
    var isVisible: Bool = false
    var center: CGPoint = CGPoint(x: 410, y: 420)
    var angleDegrees: Double = 0
    var length: CGFloat = 520
    var height: CGFloat = 68

    /// Projects a point onto the nearest straight edge of the ruler if within snapThreshold.
    func snapPointIfClose(_ point: CGPoint, snapThreshold: CGFloat = 24) -> CGPoint {
        guard isVisible else { return point }
        let rad = CGFloat(angleDegrees * .pi / 180.0)
        let dx = point.x - center.x
        let dy = point.y - center.y
        // Rotate into ruler local space
        let localX = dx * cos(-rad) - dy * sin(-rad)
        let localY = dx * sin(-rad) + dy * cos(-rad)
        guard abs(localX) <= length * 0.52 else { return point }

        let topEdge = -height / 2
        let bottomEdge = height / 2
        if abs(localY - topEdge) < snapThreshold {
            return CGPoint(
                x: center.x + localX * cos(rad) - topEdge * sin(rad),
                y: center.y + localX * sin(rad) + topEdge * cos(rad)
            )
        } else if abs(localY - bottomEdge) < snapThreshold {
            return CGPoint(
                x: center.x + localX * cos(rad) - bottomEdge * sin(rad),
                y: center.y + localX * sin(rad) + bottomEdge * cos(rad)
            )
        }
        return point
    }
}

struct RulerOverlayView: View {
    @Binding var state: RulerState
    var useMetric: Bool = true
    @State private var dragStart: CGPoint?
    @State private var startAngle: Double?

    var body: some View {
        if state.isVisible {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(VellumTheme.sapphire.opacity(0.55), lineWidth: 1.5)
                    )
                    .shadow(color: .black.opacity(0.16), radius: 12, y: 4)

                // Tick marks along top and bottom edges
                Canvas { context, size in
                    let step: CGFloat = useMetric ? 8 : 10
                    let count = Int(size.width / step)
                    for i in 0...count {
                        let x = CGFloat(i) * step
                        let isMajor = i % (useMetric ? 5 : 4) == 0
                        let tickH: CGFloat = isMajor ? 14 : 7
                        var pTop = Path()
                        pTop.move(to: CGPoint(x: x, y: 0))
                        pTop.addLine(to: CGPoint(x: x, y: tickH))
                        context.stroke(pTop, with: .color(.primary.opacity(isMajor ? 0.6 : 0.3)), lineWidth: isMajor ? 1.2 : 0.7)

                        var pBot = Path()
                        pBot.move(to: CGPoint(x: x, y: size.height))
                        pBot.addLine(to: CGPoint(x: x, y: size.height - tickH))
                        context.stroke(pBot, with: .color(.primary.opacity(isMajor ? 0.6 : 0.3)), lineWidth: isMajor ? 1.2 : 0.7)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                // Degree badge + rotate handle
                HStack(spacing: 12) {
                    Text(String(format: "%.0f°", normalizedDegrees(state.angleDegrees)))
                        .font(VellumTheme.mono(13, weight: .semibold))
                        .foregroundStyle(VellumTheme.sapphire)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(VellumTheme.surfacePrimary.opacity(0.88), in: Capsule())

                    Button {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                            state.isVisible = false
                        }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .frame(width: state.length, height: state.height)
            .rotationEffect(.degrees(state.angleDegrees))
            .position(state.center)
            .gesture(
                DragGesture()
                    .onChanged { value in
                        if dragStart == nil { dragStart = state.center }
                        if let start = dragStart {
                            state.center = CGPoint(
                                x: start.x + value.translation.width,
                                y: start.y + value.translation.height
                            )
                        }
                    }
                    .onEnded { _ in dragStart = nil }
            )
            .simultaneousGesture(
                RotationGesture()
                    .onChanged { angle in
                        if startAngle == nil { startAngle = state.angleDegrees }
                        if let base = startAngle {
                            var deg = base + angle.degrees
                            let snapped = snapAngle(deg)
                            if abs(snapped - deg) < 0.01 && abs(snapped - state.angleDegrees) > 1 {
                                VellumTheme.selectionHaptic()
                            }
                            deg = snapped
                            state.angleDegrees = deg
                        }
                    }
                    .onEnded { _ in startAngle = nil }
            )
        }
    }

    private func snapAngle(_ deg: Double) -> Double {
        let detents: [Double] = [-180, -135, -90, -45, 0, 45, 90, 135, 180]
        for d in detents {
            if abs(normalizedDegrees(deg) - d) < 3.5 {
                return d
            }
        }
        return deg
    }

    private func normalizedDegrees(_ deg: Double) -> Double {
        var d = deg.truncatingRemainder(dividingBy: 360)
        if d > 180 { d -= 360 }
        if d < -180 { d += 360 }
        return d
    }
}
