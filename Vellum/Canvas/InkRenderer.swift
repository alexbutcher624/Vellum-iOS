import Foundation
import UIKit
import CoreGraphics

/// High-performance CoreGraphics renderer for all 10 Vellum brushes, vector shapes,
/// pressure/tilt/roll dynamics, and active-recall tape.
enum InkRenderer {
    static func draw(stroke: InkStroke, in ctx: CGContext, highlighted: Bool = false) {
        ctx.saveGState()
        defer { ctx.restoreGState() }

        let baseColor = UIColor(hexString: stroke.colorHex, alpha: stroke.opacity)
        if highlighted {
            ctx.setShadow(offset: .zero, blur: 10, color: UIColor(hex: 0x2B50EC, alpha: 0.85).cgColor)
        }

        if let shape = stroke.shape {
            drawShape(shape, color: baseColor, width: stroke.width, brush: stroke.brush, in: ctx)
            return
        }

        let pts = stroke.points
        guard !pts.isEmpty else { return }

        // Single tap dot
        if pts.count == 1 {
            let p = pts[0]
            let r = max(0.8, stroke.width * 0.5)
            ctx.setFillColor(baseColor.cgColor)
            ctx.fillEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
            return
        }

        switch stroke.brush {
        case .highlighter:
            ctx.setBlendMode(.multiply)
            ctx.setStrokeColor(baseColor.cgColor)
            ctx.setLineCap(.square)
            ctx.setLineJoin(.round)
            ctx.setLineWidth(stroke.width)
            drawSmoothPath(pts, in: ctx)
            ctx.strokePath()

        case .neon:
            // Outer glow pass
            ctx.setStrokeColor(baseColor.withAlphaComponent(0.32).cgColor)
            ctx.setLineWidth(stroke.width * 2.8)
            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)
            drawSmoothPath(pts, in: ctx)
            ctx.strokePath()
            // Bright inner core
            ctx.setStrokeColor(UIColor.white.withAlphaComponent(0.88).cgColor)
            ctx.setLineWidth(max(1.2, stroke.width * 0.65))
            drawSmoothPath(pts, in: ctx)
            ctx.strokePath()

        case .dashed:
            ctx.setStrokeColor(baseColor.cgColor)
            ctx.setLineWidth(stroke.width)
            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)
            ctx.setLineDash(phase: 0, lengths: [stroke.width * 2.6, stroke.width * 2.2])
            drawSmoothPath(pts, in: ctx)
            ctx.strokePath()

        case .ballpoint, .fineliner:
            ctx.setStrokeColor(baseColor.cgColor)
            ctx.setLineWidth(stroke.width)
            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)
            drawSmoothPath(pts, in: ctx)
            ctx.strokePath()

        case .gel:
            ctx.setStrokeColor(baseColor.cgColor)
            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)
            drawVariableWidth(pts: pts, baseWidth: stroke.width, minFactor: 0.72, maxFactor: 1.25, color: baseColor, in: ctx)

        case .fountain:
            drawVariableWidth(pts: pts, baseWidth: stroke.width, minFactor: 0.36, maxFactor: 1.65, color: baseColor, in: ctx)

        case .brush:
            drawVariableWidth(pts: pts, baseWidth: stroke.width, minFactor: 0.25, maxFactor: 2.0, color: baseColor, in: ctx)

        case .calligraphy:
            drawCalligraphy(pts: pts, baseWidth: stroke.width, color: baseColor, in: ctx)

        case .pencil:
            drawGraphitePencil(pts: pts, baseWidth: stroke.width, color: baseColor, in: ctx)
        }
    }

    static func drawTape(_ tape: TapeItem, in ctx: CGContext) {
        ctx.saveGState()
        let rect = tape.rect
        let path = UIBezierPath(roundedRect: rect, cornerRadius: 6)
        let color = UIColor(hexString: tape.colorHex)

        if tape.isRevealed {
            color.withAlphaComponent(0.14).setFill()
            path.fill()
            color.withAlphaComponent(0.65).setStroke()
            path.lineWidth = 1.5
            let dash: [CGFloat] = [5, 4]
            path.setLineDash(dash, count: 2, phase: 0)
            path.stroke()
        } else {
            color.withAlphaComponent(0.96).setFill()
            path.fill()
            // Subtle diagonal hatch texture for tactile masking-tape feel
            ctx.saveGState()
            path.addClip()
            ctx.setStrokeColor(UIColor.white.withAlphaComponent(0.16).cgColor)
            ctx.setLineWidth(2.0)
            var x = rect.minX - rect.height
            while x < rect.maxX + rect.height {
                ctx.move(to: CGPoint(x: x, y: rect.maxY))
                ctx.addLine(to: CGPoint(x: x + rect.height, y: rect.minY))
                x += 12
            }
            ctx.strokePath()
            ctx.restoreGState()

            if let label = tape.label, !label.isEmpty {
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 11, weight: .semibold),
                    .foregroundColor: UIColor.white.withAlphaComponent(0.92)
                ]
                let size = (label as NSString).size(withAttributes: attrs)
                if rect.width > size.width + 14 {
                    (label as NSString).draw(at: CGPoint(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2), withAttributes: attrs)
                }
            }
        }
        ctx.restoreGState()
    }

    // MARK: - Brush Helpers

    private static func drawSmoothPath(_ pts: [StrokePoint], in ctx: CGContext) {
        ctx.beginPath()
        ctx.move(to: pts[0].cgPoint)
        if pts.count == 2 {
            ctx.addLine(to: pts[1].cgPoint)
            return
        }
        for i in 1..<(pts.count - 1) {
            let mid = CGPoint(
                x: (pts[i].x + pts[i + 1].x) * 0.5,
                y: (pts[i].y + pts[i + 1].y) * 0.5
            )
            ctx.addQuadCurve(to: mid, control: pts[i].cgPoint)
        }
        if let last = pts.last {
            ctx.addLine(to: last.cgPoint)
        }
    }

    private static func drawVariableWidth(
        pts: [StrokePoint],
        baseWidth: CGFloat,
        minFactor: CGFloat,
        maxFactor: CGFloat,
        color: UIColor,
        in ctx: CGContext
    ) {
        ctx.setStrokeColor(color.cgColor)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        var prevWidth = baseWidth * factorForPoint(pts[0], prev: nil, minF: minFactor, maxF: maxFactor)
        for i in 1..<pts.count {
            let p0 = pts[i - 1]
            let p1 = pts[i]
            let targetW = baseWidth * factorForPoint(p1, prev: p0, minF: minFactor, maxF: maxFactor)
            let w = prevWidth * 0.55 + targetW * 0.45
            ctx.setLineWidth(max(0.6, w))
            ctx.beginPath()
            ctx.move(to: p0.cgPoint)
            ctx.addLine(to: p1.cgPoint)
            ctx.strokePath()
            prevWidth = w
        }
    }

    private static func factorForPoint(_ p: StrokePoint, prev: StrokePoint?, minF: CGFloat, maxF: CGFloat) -> CGFloat {
        // Combine Apple Pencil pressure with velocity taper for natural fountain feel
        let pressureNorm = max(0.05, min(1.0, p.force))
        var velocityFactor: CGFloat = 1.0
        if let prev {
            let dist = hypot(p.x - prev.x, p.y - prev.y)
            let dt = max(0.004, p.timestamp - prev.timestamp)
            let speed = dist / CGFloat(dt)
            // Faster strokes slightly thin out
            velocityFactor = max(0.65, min(1.15, 1.15 - (speed / 2800.0)))
        }
        let raw = pressureNorm * velocityFactor
        return minF + (maxF - minF) * max(0, min(1, raw))
    }

    private static func drawCalligraphy(pts: [StrokePoint], baseWidth: CGFloat, color: UIColor, in ctx: CGContext) {
        ctx.setFillColor(color.cgColor)
        ctx.beginPath()
        for i in 1..<pts.count {
            let p0 = pts[i - 1]
            let p1 = pts[i]
            // Use nib angle modulated by Apple Pencil roll when available
            let angle: CGFloat = p1.roll != 0 ? p1.roll : (.pi / 4.0)
            let halfLen = baseWidth * max(0.55, min(1.35, 0.7 + p1.force * 0.6))
            let dx = cos(angle) * halfLen
            let dy = sin(angle) * halfLen
            let quad = UIBezierPath()
            quad.move(to: CGPoint(x: p0.x - dx, y: p0.y - dy))
            quad.addLine(to: CGPoint(x: p0.x + dx, y: p0.y + dy))
            quad.addLine(to: CGPoint(x: p1.x + dx, y: p1.y + dy))
            quad.addLine(to: CGPoint(x: p1.x - dx, y: p1.y - dy))
            quad.close()
            quad.fill()
        }
    }

    private static func drawGraphitePencil(pts: [StrokePoint], baseWidth: CGFloat, color: UIColor, in ctx: CGContext) {
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        for i in 1..<pts.count {
            let p0 = pts[i - 1]
            let p1 = pts[i]
            // Tilt sensitivity: flatter altitude widens shading stroke like real graphite!
            let tiltFactor = max(0.0, min(1.0, ((.pi / 2.0) - p1.altitude) / (.pi / 2.5)))
            let width = baseWidth * (0.85 + tiltFactor * 2.2) * (0.65 + p1.force * 0.6)
            let alpha = max(0.18, min(0.88, 0.28 + p1.force * 0.55 - tiltFactor * 0.15))

            ctx.setStrokeColor(color.withAlphaComponent(alpha).cgColor)
            ctx.setLineWidth(width)
            ctx.beginPath()
            ctx.move(to: p0.cgPoint)
            ctx.addLine(to: p1.cgPoint)
            ctx.strokePath()

            // Subtle textured grain pass
            if i % 2 == 0 {
                ctx.setStrokeColor(color.withAlphaComponent(alpha * 0.35).cgColor)
                ctx.setLineWidth(max(1.0, width * 0.45))
                ctx.beginPath()
                ctx.move(to: CGPoint(x: p0.x + 1.1, y: p0.y - 0.8))
                ctx.addLine(to: CGPoint(x: p1.x - 0.9, y: p1.y + 1.0))
                ctx.strokePath()
            }
        }
    }

    // MARK: - Shape Rendering

    private static func drawShape(_ shape: RecognizedShape, color: UIColor, width: CGFloat, brush: BrushType, in ctx: CGContext) {
        if brush.isHighlighter {
            ctx.setBlendMode(.multiply)
        }
        ctx.setStrokeColor(color.cgColor)
        ctx.setLineWidth(width)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        if brush == .dashed {
            ctx.setLineDash(phase: 0, lengths: [width * 2.6, width * 2.2])
        }

        let r = shape.rect
        let fillColor = color.withAlphaComponent(0.18)
        switch shape.kind {
        case .line:
            ctx.move(to: shape.startPoint)
            ctx.addLine(to: shape.endPoint)
            ctx.strokePath()

        case .arrow:
            drawArrow(from: shape.startPoint, to: shape.endPoint, doubleEnded: false, width: width, in: ctx)

        case .doubleArrow:
            drawArrow(from: shape.startPoint, to: shape.endPoint, doubleEnded: true, width: width, in: ctx)

        case .rectangle:
            if shape.filled { ctx.setFillColor(fillColor.cgColor); ctx.fill(r) }
            ctx.stroke(r)

        case .roundedRectangle:
            let path = UIBezierPath(roundedRect: r, cornerRadius: min(22, min(r.width, r.height) * 0.18))
            if shape.filled { ctx.addPath(path.cgPath); ctx.setFillColor(fillColor.cgColor); ctx.fillPath() }
            ctx.addPath(path.cgPath)
            ctx.strokePath()

        case .ellipse:
            if shape.filled { ctx.setFillColor(fillColor.cgColor); ctx.fillEllipse(in: r) }
            ctx.strokeEllipse(in: r)

        case .triangle:
            ctx.move(to: CGPoint(x: r.midX, y: r.minY))
            ctx.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
            ctx.addLine(to: CGPoint(x: r.minX, y: r.maxY))
            ctx.closePath()
            if shape.filled { ctx.setFillColor(fillColor.cgColor); ctx.drawPath(using: .fillStroke) } else { ctx.strokePath() }

        case .diamond:
            ctx.move(to: CGPoint(x: r.midX, y: r.minY))
            ctx.addLine(to: CGPoint(x: r.maxX, y: r.midY))
            ctx.addLine(to: CGPoint(x: r.midX, y: r.maxY))
            ctx.addLine(to: CGPoint(x: r.minX, y: r.midY))
            ctx.closePath()
            if shape.filled { ctx.setFillColor(fillColor.cgColor); ctx.drawPath(using: .fillStroke) } else { ctx.strokePath() }

        case .star:
            let center = CGPoint(x: r.midX, y: r.midY)
            let outerR = min(r.width, r.height) * 0.5
            let innerR = outerR * 0.42
            for i in 0..<10 {
                let rad = i % 2 == 0 ? outerR : innerR
                let angle = -CGFloat.pi / 2 + CGFloat(i) * .pi / 5
                let pt = CGPoint(x: center.x + cos(angle) * rad, y: center.y + sin(angle) * rad)
                if i == 0 { ctx.move(to: pt) } else { ctx.addLine(to: pt) }
            }
            ctx.closePath()
            if shape.filled { ctx.setFillColor(fillColor.cgColor); ctx.drawPath(using: .fillStroke) } else { ctx.strokePath() }
        }
    }

    private static func drawArrow(from start: CGPoint, to end: CGPoint, doubleEnded: Bool, width: CGFloat, in ctx: CGContext) {
        ctx.move(to: start)
        ctx.addLine(to: end)
        ctx.strokePath()

        let headLen = max(12, width * 4.2)
        let angle = atan2(end.y - start.y, end.x - start.x)

        let drawHead: (CGPoint, CGFloat) -> Void = { tip, dir in
            let p1 = CGPoint(x: tip.x - headLen * cos(dir - .pi / 6), y: tip.y - headLen * sin(dir - .pi / 6))
            let p2 = CGPoint(x: tip.x - headLen * cos(dir + .pi / 6), y: tip.y - headLen * sin(dir + .pi / 6))
            ctx.move(to: p1)
            ctx.addLine(to: tip)
            ctx.addLine(to: p2)
            ctx.strokePath()
        }

        drawHead(end, angle)
        if doubleEnded {
            drawHead(start, angle + .pi)
        }
    }
}
