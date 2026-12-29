import Foundation
import UIKit
import CoreGraphics

/// Renders all 22 Vellum paper templates as crisp CoreGraphics vectors at any zoom level.
enum PaperTemplateRenderer {
    static func draw(template: PaperTemplate, tone: PaperTone, in ctx: CGContext, rect: CGRect) {
        ctx.saveGState()
        // Base paper fill
        UIColor(hexString: tone.backgroundHex).setFill()
        ctx.fill(rect)

        let lineColor = UIColor(hexString: tone.lineHex)
        let accentColor = tone.isDark
            ? UIColor(hex: 0x5E81FF, alpha: 0.48)
            : UIColor(hex: 0x2B50EC, alpha: 0.30)
        let marginRed = tone.isDark
            ? UIColor(hex: 0xF06E62, alpha: 0.42)
            : UIColor(hex: 0xD14B3F, alpha: 0.38)
        let mutedText = UIColor(hexString: tone.lineHex).withAlphaComponent(tone.isDark ? 0.95 : 0.85)

        ctx.setShouldAntialias(true)

        switch template {
        case .blank:
            break

        case .ruledNarrow:
            drawRuled(ctx: ctx, rect: rect, spacing: 24, topMargin: 72, leftMargin: 64, lineColor: lineColor, marginColor: marginRed)

        case .ruledCollege:
            drawRuled(ctx: ctx, rect: rect, spacing: 31, topMargin: 82, leftMargin: 68, lineColor: lineColor, marginColor: marginRed)

        case .ruledWide:
            drawRuled(ctx: ctx, rect: rect, spacing: 40, topMargin: 88, leftMargin: 72, lineColor: lineColor, marginColor: marginRed)

        case .gridSmall:
            drawGrid(ctx: ctx, rect: rect, spacing: 20, majorEvery: 5, color: lineColor.withAlphaComponent(0.55), majorColor: lineColor)

        case .gridMedium:
            drawGrid(ctx: ctx, rect: rect, spacing: 28, majorEvery: 0, color: lineColor.withAlphaComponent(0.65), majorColor: lineColor)

        case .gridEngineering:
            drawGrid(ctx: ctx, rect: rect, spacing: 20, majorEvery: 5, color: lineColor.withAlphaComponent(0.38), majorColor: lineColor.withAlphaComponent(0.9))
            ctx.setStrokeColor(accentColor.cgColor)
            ctx.setLineWidth(1.4)
            ctx.stroke(rect.insetBy(dx: 28, dy: 28))

        case .dotted:
            drawDotGrid(ctx: ctx, rect: rect, spacing: 26, radius: 1.5, color: lineColor)

        case .isometric:
            drawIsometric(ctx: ctx, rect: rect, spacing: 34, color: lineColor.withAlphaComponent(0.55))

        case .cornell:
            drawCornell(ctx: ctx, rect: rect, lineColor: lineColor, accentColor: accentColor, textColor: mutedText)

        case .twoColumn:
            drawRuled(ctx: ctx, rect: rect, spacing: 30, topMargin: 76, leftMargin: 0, lineColor: lineColor.withAlphaComponent(0.6), marginColor: nil)
            ctx.setStrokeColor(accentColor.cgColor)
            ctx.setLineWidth(1.5)
            ctx.move(to: CGPoint(x: rect.midX, y: rect.minY + 48))
            ctx.addLine(to: CGPoint(x: rect.midX, y: rect.maxY - 32))
            ctx.strokePath()

        case .threeColumn:
            drawRuled(ctx: ctx, rect: rect, spacing: 30, topMargin: 76, leftMargin: 0, lineColor: lineColor.withAlphaComponent(0.55), marginColor: nil)
            ctx.setStrokeColor(accentColor.cgColor)
            ctx.setLineWidth(1.2)
            for frac in [1.0 / 3.0, 2.0 / 3.0] {
                let x = rect.minX + rect.width * CGFloat(frac)
                ctx.move(to: CGPoint(x: x, y: rect.minY + 48))
                ctx.addLine(to: CGPoint(x: x, y: rect.maxY - 32))
            }
            ctx.strokePath()

        case .dailyPlanner:
            drawDailyPlanner(ctx: ctx, rect: rect, lineColor: lineColor, accentColor: accentColor, textColor: mutedText)

        case .weeklyPlanner:
            drawWeeklyPlanner(ctx: ctx, rect: rect, lineColor: lineColor, accentColor: accentColor, textColor: mutedText)

        case .habitTracker:
            drawHabitTracker(ctx: ctx, rect: rect, lineColor: lineColor, accentColor: accentColor, textColor: mutedText)

        case .meetingMinutes:
            drawMeetingMinutes(ctx: ctx, rect: rect, lineColor: lineColor, accentColor: accentColor, textColor: mutedText)

        case .checklist:
            drawChecklist(ctx: ctx, rect: rect, lineColor: lineColor, accentColor: accentColor, textColor: mutedText)

        case .storyboard:
            drawStoryboard(ctx: ctx, rect: rect, lineColor: lineColor, textColor: mutedText)

        case .musicStaff:
            drawMusicStaff(ctx: ctx, rect: rect, lineColor: lineColor)

        case .guitarTab:
            drawGuitarTab(ctx: ctx, rect: rect, lineColor: lineColor, textColor: mutedText)

        case .flashcardGrid:
            drawFlashcardGrid(ctx: ctx, rect: rect, lineColor: lineColor, textColor: mutedText)

        case .kanban:
            drawKanban(ctx: ctx, rect: rect, lineColor: lineColor, accentColor: accentColor, textColor: mutedText)
        }

        ctx.restoreGState()
    }

    // MARK: - Helpers

    private static func drawRuled(ctx: CGContext, rect: CGRect, spacing: CGFloat, topMargin: CGFloat, leftMargin: CGFloat, lineColor: UIColor, marginColor: UIColor?) {
        ctx.setStrokeColor(lineColor.cgColor)
        ctx.setLineWidth(0.75)
        var y = rect.minY + topMargin
        while y < rect.maxY - 24 {
            ctx.move(to: CGPoint(x: rect.minX + 20, y: y))
            ctx.addLine(to: CGPoint(x: rect.maxX - 20, y: y))
            y += spacing
        }
        ctx.strokePath()

        if let marginColor, leftMargin > 0 {
            ctx.setStrokeColor(marginColor.cgColor)
            ctx.setLineWidth(1.2)
            ctx.move(to: CGPoint(x: rect.minX + leftMargin, y: rect.minY))
            ctx.addLine(to: CGPoint(x: rect.minX + leftMargin, y: rect.maxY))
            ctx.strokePath()
        }
    }

    private static func drawGrid(ctx: CGContext, rect: CGRect, spacing: CGFloat, majorEvery: Int, color: UIColor, majorColor: UIColor) {
        var col = 0
        var x = rect.minX
        while x <= rect.maxX {
            let isMajor = majorEvery > 0 && (col % majorEvery == 0)
            ctx.setStrokeColor((isMajor ? majorColor : color).cgColor)
            ctx.setLineWidth(isMajor ? 1.0 : 0.55)
            ctx.move(to: CGPoint(x: x, y: rect.minY))
            ctx.addLine(to: CGPoint(x: x, y: rect.maxY))
            ctx.strokePath()
            x += spacing
            col += 1
        }
        var row = 0
        var y = rect.minY
        while y <= rect.maxY {
            let isMajor = majorEvery > 0 && (row % majorEvery == 0)
            ctx.setStrokeColor((isMajor ? majorColor : color).cgColor)
            ctx.setLineWidth(isMajor ? 1.0 : 0.55)
            ctx.move(to: CGPoint(x: rect.minX, y: y))
            ctx.addLine(to: CGPoint(x: rect.maxX, y: y))
            ctx.strokePath()
            y += spacing
            row += 1
        }
    }

    private static func drawDotGrid(ctx: CGContext, rect: CGRect, spacing: CGFloat, radius: CGFloat, color: UIColor) {
        ctx.setFillColor(color.cgColor)
        var y = rect.minY + spacing * 0.8
        while y < rect.maxY - 12 {
            var x = rect.minX + spacing * 0.8
            while x < rect.maxX - 12 {
                ctx.fillEllipse(in: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
                x += spacing
            }
            y += spacing
        }
    }

    private static func drawIsometric(ctx: CGContext, rect: CGRect, spacing: CGFloat, color: UIColor) {
        ctx.saveGState()
        ctx.clip(to: rect)
        ctx.setStrokeColor(color.cgColor)
        ctx.setLineWidth(0.6)
        let diagStep = spacing
        let extent = rect.width + rect.height
        let dx = diagStep * 1.73205 // sqrt(3)
        var offset = -extent
        while offset <= extent * 2 {
            ctx.move(to: CGPoint(x: rect.minX + offset, y: rect.minY))
            ctx.addLine(to: CGPoint(x: rect.minX + offset + extent, y: rect.minY + extent / 1.73205))
            ctx.move(to: CGPoint(x: rect.minX + offset, y: rect.minY))
            ctx.addLine(to: CGPoint(x: rect.minX + offset - extent, y: rect.minY + extent / 1.73205))
            offset += dx / 1.5
        }
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func drawCornell(ctx: CGContext, rect: CGRect, lineColor: UIColor, accentColor: UIColor, textColor: UIColor) {
        let cueX = rect.minX + rect.width * 0.22
        let headerY = rect.minY + 148
        let summaryY = rect.maxY - 155

        ctx.setStrokeColor(lineColor.withAlphaComponent(0.65).cgColor)
        ctx.setLineWidth(0.75)
        var y = headerY + 34
        while y < summaryY - 14 {
            ctx.move(to: CGPoint(x: cueX + 8, y: y))
            ctx.addLine(to: CGPoint(x: rect.maxX - 24, y: y))
            y += 30
        }
        ctx.strokePath()

        ctx.setStrokeColor(accentColor.cgColor)
        ctx.setLineWidth(1.5)
        ctx.move(to: CGPoint(x: rect.minX + 24, y: headerY))
        ctx.addLine(to: CGPoint(x: rect.maxX - 24, y: headerY))
        ctx.move(to: CGPoint(x: cueX, y: headerY))
        ctx.addLine(to: CGPoint(x: cueX, y: summaryY))
        ctx.move(to: CGPoint(x: rect.minX + 24, y: summaryY))
        ctx.addLine(to: CGPoint(x: rect.maxX - 24, y: summaryY))
        ctx.strokePath()

        drawLabel("CUES & QUESTIONS", at: CGPoint(x: rect.minX + 30, y: headerY + 8), color: textColor, size: 10)
        drawLabel("NOTES", at: CGPoint(x: cueX + 12, y: headerY + 8), color: textColor, size: 10)
        drawLabel("SUMMARY", at: CGPoint(x: rect.minX + 30, y: summaryY + 8), color: textColor, size: 10)
    }

    private static func drawDailyPlanner(ctx: CGContext, rect: CGRect, lineColor: UIColor, accentColor: UIColor, textColor: UIColor) {
        drawLabel("DAILY SCHEDULE", at: CGPoint(x: rect.minX + 36, y: rect.minY + 34), color: accentColor, size: 13)
        let splitX = rect.minX + rect.width * 0.56
        ctx.setStrokeColor(accentColor.cgColor)
        ctx.setLineWidth(1.2)
        ctx.move(to: CGPoint(x: rect.minX + 36, y: rect.minY + 62))
        ctx.addLine(to: CGPoint(x: rect.maxX - 36, y: rect.minY + 62))
        ctx.move(to: CGPoint(x: splitX, y: rect.minY + 76))
        ctx.addLine(to: CGPoint(x: splitX, y: rect.maxY - 36))
        ctx.strokePath()

        let startHour = 6
        let rows = 16
        let rowH = (rect.height - 130) / CGFloat(rows)
        ctx.setStrokeColor(lineColor.cgColor)
        ctx.setLineWidth(0.7)
        for i in 0...rows {
            let y = rect.minY + 88 + CGFloat(i) * rowH
            ctx.move(to: CGPoint(x: rect.minX + 36, y: y))
            ctx.addLine(to: CGPoint(x: splitX - 18, y: y))
            if i < rows {
                let hr = startHour + i
                let label = String(format: "%02d:00", hr)
                drawLabel(label, at: CGPoint(x: rect.minX + 38, y: y + 4), color: textColor, size: 10)
            }
        }
        ctx.strokePath()

        drawLabel("TOP PRIORITIES", at: CGPoint(x: splitX + 18, y: rect.minY + 80), color: textColor, size: 10)
        for i in 0..<5 {
            let y = rect.minY + 112 + CGFloat(i) * 38
            ctx.stroke(CGRect(x: splitX + 18, y: y - 12, width: 15, height: 15))
            ctx.move(to: CGPoint(x: splitX + 42, y: y + 4))
            ctx.addLine(to: CGPoint(x: rect.maxX - 36, y: y + 4))
        }
        ctx.strokePath()

        drawLabel("NOTES & REFLECTION", at: CGPoint(x: splitX + 18, y: rect.minY + 325), color: textColor, size: 10)
        var ny = rect.minY + 360
        while ny < rect.maxY - 40 {
            ctx.move(to: CGPoint(x: splitX + 18, y: ny))
            ctx.addLine(to: CGPoint(x: rect.maxX - 36, y: ny))
            ny += 30
        }
        ctx.strokePath()
    }

    private static func drawWeeklyPlanner(ctx: CGContext, rect: CGRect, lineColor: UIColor, accentColor: UIColor, textColor: UIColor) {
        drawLabel("WEEKLY PLANNER", at: CGPoint(x: rect.minX + 36, y: rect.minY + 34), color: accentColor, size: 13)
        let days = ["MONDAY", "TUESDAY", "WEDNESDAY", "THURSDAY", "FRIDAY", "SATURDAY", "SUNDAY", "NOTES & GOALS"]
        let cols = 2
        let rows = 4
        let pad: CGFloat = 34
        let gap: CGFloat = 18
        let boxW = (rect.width - pad * 2 - gap) / CGFloat(cols)
        let boxH = (rect.height - 135 - gap * CGFloat(rows - 1)) / CGFloat(rows)

        for i in 0..<days.count {
            let r = i / cols
            let c = i % cols
            let x = rect.minX + pad + CGFloat(c) * (boxW + gap)
            let y = rect.minY + 96 + CGFloat(r) * (boxH + gap)
            let box = CGRect(x: x, y: y, width: boxW, height: boxH)
            let path = UIBezierPath(roundedRect: box, cornerRadius: 10)
            lineColor.setStroke()
            path.lineWidth = 1.0
            path.stroke()
            drawLabel(days[i], at: CGPoint(x: x + 12, y: y + 10), color: accentColor, size: 10)
            ctx.setStrokeColor(lineColor.withAlphaComponent(0.55).cgColor)
            ctx.setLineWidth(0.6)
            var ly = y + 36
            while ly < y + boxH - 12 {
                ctx.move(to: CGPoint(x: x + 12, y: ly))
                ctx.addLine(to: CGPoint(x: x + boxW - 12, y: ly))
                ly += 24
            }
            ctx.strokePath()
        }
    }

    private static func drawHabitTracker(ctx: CGContext, rect: CGRect, lineColor: UIColor, accentColor: UIColor, textColor: UIColor) {
        drawLabel("MONTHLY HABIT TRACKER", at: CGPoint(x: rect.minX + 36, y: rect.minY + 34), color: accentColor, size: 13)
        let startX = rect.minX + 200
        let startY = rect.minY + 92
        let cols = 31
        let rows = 20
        let cellW = (rect.width - 236) / CGFloat(cols)
        let cellH = min(38, (rect.height - 150) / CGFloat(rows))

        for c in 0..<cols {
            drawLabel("\(c + 1)", at: CGPoint(x: startX + CGFloat(c) * cellW + 3, y: startY - 18), color: textColor, size: 8)
        }
        ctx.setStrokeColor(lineColor.cgColor)
        ctx.setLineWidth(0.6)
        for r in 0...rows {
            let y = startY + CGFloat(r) * cellH
            ctx.move(to: CGPoint(x: rect.minX + 36, y: y))
            ctx.addLine(to: CGPoint(x: rect.maxX - 36, y: y))
        }
        for c in 0...cols {
            let x = startX + CGFloat(c) * cellW
            ctx.move(to: CGPoint(x: x, y: startY))
            ctx.addLine(to: CGPoint(x: x, y: startY + CGFloat(rows) * cellH))
        }
        ctx.strokePath()
    }

    private static func drawMeetingMinutes(ctx: CGContext, rect: CGRect, lineColor: UIColor, accentColor: UIColor, textColor: UIColor) {
        drawLabel("MEETING NOTES", at: CGPoint(x: rect.minX + 36, y: rect.minY + 32), color: accentColor, size: 13)
        let headerRect = CGRect(x: rect.minX + 36, y: rect.minY + 60, width: rect.width - 72, height: 92)
        UIBezierPath(roundedRect: headerRect, cornerRadius: 10).stroke(color: lineColor, width: 1.0)
        drawLabel("DATE / TIME", at: CGPoint(x: headerRect.minX + 14, y: headerRect.minY + 12), color: textColor, size: 9)
        drawLabel("ATTENDEES", at: CGPoint(x: headerRect.midX + 14, y: headerRect.minY + 12), color: textColor, size: 9)
        drawLabel("AGENDA", at: CGPoint(x: headerRect.minX + 14, y: headerRect.minY + 52), color: textColor, size: 9)

        drawLabel("DISCUSSION & DECISIONS", at: CGPoint(x: rect.minX + 36, y: rect.minY + 178), color: textColor, size: 10)
        drawRuled(ctx: ctx, rect: CGRect(x: rect.minX, y: rect.minY + 195, width: rect.width, height: rect.height - 390), spacing: 30, topMargin: 12, leftMargin: 0, lineColor: lineColor.withAlphaComponent(0.65), marginColor: nil)

        let actionY = rect.maxY - 190
        drawLabel("ACTION ITEMS", at: CGPoint(x: rect.minX + 36, y: actionY), color: accentColor, size: 10)
        ctx.setStrokeColor(lineColor.cgColor)
        ctx.setLineWidth(0.9)
        for i in 0..<4 {
            let y = actionY + 34 + CGFloat(i) * 34
            ctx.stroke(CGRect(x: rect.minX + 36, y: y - 12, width: 14, height: 14))
            ctx.move(to: CGPoint(x: rect.minX + 60, y: y + 3))
            ctx.addLine(to: CGPoint(x: rect.maxX - 36, y: y + 3))
        }
        ctx.strokePath()
    }

    private static func drawChecklist(ctx: CGContext, rect: CGRect, lineColor: UIColor, accentColor: UIColor, textColor: UIColor) {
        drawLabel("CHECKLIST", at: CGPoint(x: rect.minX + 36, y: rect.minY + 34), color: accentColor, size: 13)
        ctx.setStrokeColor(lineColor.cgColor)
        ctx.setLineWidth(0.85)
        var y = rect.minY + 88
        while y < rect.maxY - 36 {
            let box = CGRect(x: rect.minX + 40, y: y - 15, width: 16, height: 16)
            UIBezierPath(roundedRect: box, cornerRadius: 4).stroke(color: accentColor, width: 1.1)
            ctx.move(to: CGPoint(x: rect.minX + 70, y: y + 3))
            ctx.addLine(to: CGPoint(x: rect.maxX - 40, y: y + 3))
            ctx.strokePath()
            y += 38
        }
    }

    private static func drawStoryboard(ctx: CGContext, rect: CGRect, lineColor: UIColor, textColor: UIColor) {
        let cols = 2, rows = 3
        let pad: CGFloat = 40, gap: CGFloat = 24
        let w = (rect.width - pad * 2 - gap) / CGFloat(cols)
        let h = (rect.height - pad * 2 - gap * CGFloat(rows - 1)) / CGFloat(rows)
        for i in 0..<(cols * rows) {
            let r = i / cols, c = i % cols
            let x = rect.minX + pad + CGFloat(c) * (w + gap)
            let y = rect.minY + pad + CGFloat(r) * (h + gap)
            let frame = CGRect(x: x, y: y, width: w, height: h - 42)
            UIBezierPath(roundedRect: frame, cornerRadius: 8).stroke(color: lineColor, width: 1.1)
            drawLabel("SCENE \(i + 1)", at: CGPoint(x: x, y: y + h - 34), color: textColor, size: 9)
        }
    }

    private static func drawMusicStaff(ctx: CGContext, rect: CGRect, lineColor: UIColor) {
        ctx.setStrokeColor(lineColor.cgColor)
        ctx.setLineWidth(0.9)
        var staffY = rect.minY + 72
        while staffY < rect.maxY - 90 {
            for s in 0..<5 {
                let y = staffY + CGFloat(s) * 10
                ctx.move(to: CGPoint(x: rect.minX + 42, y: y))
                ctx.addLine(to: CGPoint(x: rect.maxX - 42, y: y))
            }
            staffY += 96
        }
        ctx.strokePath()
    }

    private static func drawGuitarTab(ctx: CGContext, rect: CGRect, lineColor: UIColor, textColor: UIColor) {
        ctx.setStrokeColor(lineColor.cgColor)
        ctx.setLineWidth(0.9)
        var tabY = rect.minY + 72
        while tabY < rect.maxY - 100 {
            drawLabel("T", at: CGPoint(x: rect.minX + 42, y: tabY + 2), color: textColor, size: 11)
            drawLabel("A", at: CGPoint(x: rect.minX + 42, y: tabY + 22), color: textColor, size: 11)
            drawLabel("B", at: CGPoint(x: rect.minX + 42, y: tabY + 42), color: textColor, size: 11)
            for s in 0..<6 {
                let y = tabY + CGFloat(s) * 12
                ctx.move(to: CGPoint(x: rect.minX + 58, y: y))
                ctx.addLine(to: CGPoint(x: rect.maxX - 42, y: y))
            }
            tabY += 116
        }
        ctx.strokePath()
    }

    private static func drawFlashcardGrid(ctx: CGContext, rect: CGRect, lineColor: UIColor, textColor: UIColor) {
        let cols = 2, rows = 4
        let pad: CGFloat = 32, gap: CGFloat = 18
        let w = (rect.width - pad * 2 - gap) / CGFloat(cols)
        let h = (rect.height - pad * 2 - gap * CGFloat(rows - 1)) / CGFloat(rows)
        for i in 0..<(cols * rows) {
            let r = i / cols, c = i % cols
            let x = rect.minX + pad + CGFloat(c) * (w + gap)
            let y = rect.minY + pad + CGFloat(r) * (h + gap)
            let card = CGRect(x: x, y: y, width: w, height: h)
            let path = UIBezierPath(roundedRect: card, cornerRadius: 10)
            lineColor.setStroke()
            path.lineWidth = 1.0
            let dash: [CGFloat] = [5, 4]
            path.setLineDash(dash, count: 2, phase: 0)
            path.stroke()
            drawLabel("CARD \(i + 1)", at: CGPoint(x: x + 12, y: y + 10), color: textColor, size: 9)
        }
    }

    private static func drawKanban(ctx: CGContext, rect: CGRect, lineColor: UIColor, accentColor: UIColor, textColor: UIColor) {
        let titles = ["TO DO", "IN PROGRESS", "DONE"]
        let pad: CGFloat = 28, gap: CGFloat = 16
        let colW = (rect.width - pad * 2 - gap * 2) / 3
        for (i, title) in titles.enumerated() {
            let x = rect.minX + pad + CGFloat(i) * (colW + gap)
            let box = CGRect(x: x, y: rect.minY + 46, width: colW, height: rect.height - 84)
            UIBezierPath(roundedRect: box, cornerRadius: 12).stroke(color: lineColor.withAlphaComponent(0.75), width: 1.0)
            drawLabel(title, at: CGPoint(x: x + 14, y: rect.minY + 58), color: accentColor, size: 11)
            ctx.setStrokeColor(lineColor.withAlphaComponent(0.55).cgColor)
            ctx.setLineWidth(0.75)
            ctx.move(to: CGPoint(x: x + 10, y: rect.minY + 84))
            ctx.addLine(to: CGPoint(x: x + colW - 10, y: rect.minY + 84))
            ctx.strokePath()
        }
    }

    private static func drawLabel(_ text: String, at point: CGPoint, color: UIColor, size: CGFloat) {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: size, weight: .semibold),
            .foregroundColor: color
        ]
        (text as NSString).draw(at: point, withAttributes: attrs)
    }
}

private extension UIBezierPath {
    func stroke(color: UIColor, width: CGFloat) {
        color.setStroke()
        lineWidth = width
        stroke()
    }
}
