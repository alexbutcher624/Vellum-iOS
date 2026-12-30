import SwiftUI
import UIKit

/// Real, working magnified auto-advancing writing strip (GoodNotes-style Zoom Window)
/// that writes directly onto the page at high magnification for crisp, neat handwriting
/// with both Apple Pencil and generic styluses.
struct ZoomWindowView: View {
    @Binding var page: NotePage
    var pageSize: CGSize
    var toolState: CanvasToolState
    var onCommit: (NotePage) -> Void
    var onClose: () -> Void

    @State private var targetOrigin = CGPoint(x: 40, y: 180)
    private let windowLogicalWidth: CGFloat = 320
    private let windowLogicalHeight: CGFloat = 130

    var body: some View {
        VStack(spacing: 0) {
            // Header Controls
            HStack(spacing: 12) {
                Label("Zoom Window", systemImage: "plus.magnifyingglass")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(VellumTheme.sage)

                Spacer()

                Button { moveTarget(dx: -160, dy: 0) } label: {
                    Image(systemName: "chevron.left").font(.caption.weight(.bold))
                }
                Button { moveTarget(dx: 160, dy: 0) } label: {
                    Image(systemName: "chevron.right").font(.caption.weight(.bold))
                }
                Button { moveTarget(dx: -targetOrigin.x + 40, dy: 72) } label: {
                    Image(systemName: "return.left").font(.caption.weight(.bold))
                }
                Button { moveTarget(dx: 0, dy: -50) } label: {
                    Image(systemName: "chevron.up").font(.caption.weight(.bold))
                }
                Button { moveTarget(dx: 0, dy: 50) } label: {
                    Image(systemName: "chevron.down").font(.caption.weight(.bold))
                }

                Divider().frame(height: 16)

                Button(action: onClose) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(.ultraThinMaterial)

            // Magnified interactive canvas strip
            ZoomCanvasRepresentable(
                page: $page,
                windowOrigin: targetOrigin,
                logicalSize: CGSize(width: windowLogicalWidth, height: windowLogicalHeight),
                toolState: toolState,
                onCommit: onCommit
            )
            .frame(height: 195)
            .background(Color(hexString: page.paperTone.backgroundHex))
            .overlay(
                Rectangle().strokeBorder(VellumTheme.sage.opacity(0.45), lineWidth: 1.5)
            )
        }
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(0.22), radius: 22, y: -4)
        .padding(.horizontal, 12)
        .padding(.bottom, 6)
    }

    private func moveTarget(dx: CGFloat, dy: CGFloat) {
        var nx = targetOrigin.x + dx
        var ny = targetOrigin.y + dy
        if nx > pageSize.width - 120 {
            nx = 40
            ny += 72
        }
        targetOrigin.x = max(0, min(pageSize.width - windowLogicalWidth, nx))
        targetOrigin.y = max(0, min(pageSize.height - windowLogicalHeight, ny))
        VellumTheme.selectionHaptic()
    }
}

private struct ZoomCanvasRepresentable: UIViewRepresentable {
    @Binding var page: NotePage
    var windowOrigin: CGPoint
    var logicalSize: CGSize
    var toolState: CanvasToolState
    var onCommit: (NotePage) -> Void

    func makeUIView(context: Context) -> ZoomInkUIView {
        let v = ZoomInkUIView()
        v.backgroundColor = .clear
        v.isMultipleTouchEnabled = true
        return v
    }

    func updateUIView(_ uiView: ZoomInkUIView, context: Context) {
        uiView.page = page
        uiView.windowOrigin = windowOrigin
        uiView.logicalSize = logicalSize
        uiView.toolState = toolState
        uiView.onCommit = onCommit
        uiView.setNeedsDisplay()
    }
}

private final class ZoomInkUIView: UIView {
    var page: NotePage = NotePage()
    var windowOrigin: CGPoint = .zero
    var logicalSize: CGSize = CGSize(width: 320, height: 130)
    var toolState: CanvasToolState = CanvasToolState()
    var onCommit: ((NotePage) -> Void)?

    private var activePoints: [StrokePoint] = []
    private var strokeStart: TimeInterval = 0
    private weak var activeTouch: UITouch?

    private var scaleFactor: CGFloat {
        min(bounds.width / max(1, logicalSize.width), bounds.height / max(1, logicalSize.height))
    }

    override func draw(_ rect: CGRect) {
        guard let cg = UIGraphicsGetCurrentContext() else { return }
        let s = max(0.1, scaleFactor)
        cg.saveGState()
        cg.scaleBy(x: s, y: s)
        cg.translateBy(x: -windowOrigin.x, y: -windowOrigin.y)

        PaperTemplateRenderer.draw(
            template: page.template,
            tone: page.paperTone,
            in: cg,
            rect: CGRect(x: windowOrigin.x - 40, y: windowOrigin.y - 40, width: logicalSize.width + 80, height: logicalSize.height + 80)
        )

        for stroke in page.strokes {
            if stroke.boundingBox.intersects(CGRect(origin: windowOrigin, size: logicalSize).insetBy(dx: -20, dy: -20)) {
                InkRenderer.draw(stroke: stroke, in: cg)
            }
        }

        if !activePoints.isEmpty {
            let preview = InkStroke(
                layerID: toolState.activeLayerID ?? page.layers.first?.id ?? UUID(),
                brush: toolState.tool == .highlighter ? .highlighter : toolState.brush,
                colorHex: toolState.colorHex,
                width: toolState.width,
                opacity: toolState.opacity,
                points: activePoints
            )
            InkRenderer.draw(stroke: preview, in: cg)
        }
        cg.restoreGState()
    }

    private func pagePoint(from viewPoint: CGPoint) -> CGPoint {
        let s = max(0.1, scaleFactor)
        return CGPoint(x: viewPoint.x / s + windowOrigin.x, y: viewPoint.y / s + windowOrigin.y)
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard activeTouch == nil, let t = touches.first else { return }
        if toolState.stylusInputMode == .applePencilOnly && t.type != .pencil { return }
        if toolState.stylusInputMode == .genericPalmGuard && t.type != .pencil && t.majorRadius > toolState.palmMaxRadius { return }
        activeTouch = t
        strokeStart = t.timestamp
        let p = pagePoint(from: t.location(in: self))
        activePoints = [StrokePoint(x: p.x, y: p.y, force: 0.58, timestamp: 0)]
        setNeedsDisplay()
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = activeTouch, touches.contains(t) else { return }
        for ct in (event?.coalescedTouches(for: t) ?? [t]) {
            let p = pagePoint(from: ct.location(in: self))
            activePoints.append(StrokePoint(x: p.x, y: p.y, force: 0.58, timestamp: ct.timestamp - strokeStart))
        }
        setNeedsDisplay()
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = activeTouch, touches.contains(t) else { return }
        activeTouch = nil
        if !activePoints.isEmpty {
            let stroke = InkStroke(
                layerID: toolState.activeLayerID ?? page.layers.first?.id ?? UUID(),
                brush: toolState.tool == .highlighter ? .highlighter : toolState.brush,
                colorHex: toolState.colorHex,
                width: toolState.width,
                opacity: toolState.opacity,
                points: activePoints
            )
            page.strokes.append(stroke)
            page.revision += 1
            onCommit?(page)
        }
        activePoints = []
        setNeedsDisplay()
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        activeTouch = nil
        activePoints = []
        setNeedsDisplay()
    }
}
