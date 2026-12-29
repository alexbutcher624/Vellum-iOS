import Foundation
import CoreGraphics

/// Pure Swift geometric classifier that snaps hand-drawn strokes into clean vector shapes.
enum ShapeRecognizer {
    static func recognize(points: [StrokePoint], allowClosedShapes: Bool = true) -> RecognizedShape? {
        guard points.count >= 6 else { return nil }
        let cgPoints = points.map { $0.cgPoint }
        guard let first = cgPoints.first, let last = cgPoints.last else { return nil }

        let totalLen = pathLength(cgPoints)
        guard totalLen > 28 else { return nil }

        let directDist = hypot(last.x - first.x, last.y - first.y)
        let bounds = boundingRect(cgPoints)
        let diag = hypot(bounds.width, bounds.height)
        guard diag > 18 else { return nil }

        // 1. Check straight line (very low max perpendicular deviation)
        let straightRatio = directDist / totalLen
        let maxDev = maxDistanceFromLine(cgPoints, start: first, end: last)
        if straightRatio > 0.88 && maxDev < max(10, directDist * 0.085) {
            return RecognizedShape(
                kind: .line,
                startX: first.x,
                startY: first.y,
                endX: last.x,
                endY: last.y
            )
        }

        // 2. Check arrow (dominant straight shaft with short bent head near the end)
        if let arrow = detectArrow(points: cgPoints, totalLen: totalLen) {
            return arrow
        }

        guard allowClosedShapes else { return nil }

        // 3. Closed shapes: start and end reasonably close relative to perimeter/diagonal
        let closedGap = hypot(last.x - first.x, last.y - first.y)
        let isClosed = closedGap < max(36, diag * 0.28)
        guard isClosed, bounds.width > 20, bounds.height > 20 else { return nil }

        // Resample to 64 evenly spaced points for reliable geometric comparison
        let resampled = resample(cgPoints, count: 64)
        let corners = detectCorners(resampled)
        let circularity = computeCircularity(resampled, bounds: bounds)

        // Circle / Ellipse
        if circularity < 0.145 && corners.count <= 2 {
            return RecognizedShape(
                kind: .ellipse,
                startX: bounds.minX,
                startY: bounds.minY,
                endX: bounds.maxX,
                endY: bounds.maxY
            )
        }

        // Triangle (3 dominant corners)
        if corners.count == 3 {
            return RecognizedShape(
                kind: .triangle,
                startX: bounds.minX,
                startY: bounds.minY,
                endX: bounds.maxX,
                endY: bounds.maxY
            )
        }

        // Star (many alternating corners)
        if corners.count >= 8 && corners.count <= 12 {
            return RecognizedShape(
                kind: .star,
                startX: bounds.minX,
                startY: bounds.minY,
                endX: bounds.maxX,
                endY: bounds.maxY
            )
        }

        // Diamond vs Rectangle
        if corners.count == 4 || corners.count == 5 {
            if isDiamondShape(corners: Array(corners.prefix(4)), bounds: bounds) {
                return RecognizedShape(
                    kind: .diamond,
                    startX: bounds.minX,
                    startY: bounds.minY,
                    endX: bounds.maxX,
                    endY: bounds.maxY
                )
            }
            return RecognizedShape(
                kind: .rectangle,
                startX: bounds.minX,
                startY: bounds.minY,
                endX: bounds.maxX,
                endY: bounds.maxY
            )
        }

        // Fallback to ellipse if fairly round, else rectangle
        if circularity < 0.20 {
            return RecognizedShape(
                kind: .ellipse,
                startX: bounds.minX,
                startY: bounds.minY,
                endX: bounds.maxX,
                endY: bounds.maxY
            )
        }

        if fillRatio(cgPoints, bounds: bounds) > 0.72 {
            return RecognizedShape(
                kind: .roundedRectangle,
                startX: bounds.minX,
                startY: bounds.minY,
                endX: bounds.maxX,
                endY: bounds.maxY
            )
        }

        return nil
    }

    // MARK: - Helpers

    private static func detectArrow(points: [CGPoint], totalLen: CGFloat) -> RecognizedShape? {
        guard points.count >= 12 else { return nil }
        let splitIdx = Int(Double(points.count) * 0.72)
        guard splitIdx > 3 else { return nil }
        let shaft = Array(points[0...splitIdx])
        let shaftLen = pathLength(shaft)
        guard shaftLen > totalLen * 0.50, let shaftStart = shaft.first, let shaftEnd = shaft.last else { return nil }

        let shaftDist = hypot(shaftEnd.x - shaftStart.x, shaftEnd.y - shaftStart.y)
        guard shaftDist > 24, (shaftDist / shaftLen) > 0.88 else { return nil }
        let maxShaftDev = maxDistanceFromLine(shaft, start: shaftStart, end: shaftEnd)
        guard maxShaftDev < max(12, shaftDist * 0.1) else { return nil }

        let head = Array(points[splitIdx..<points.count])
        guard let headEnd = head.last else { return nil }
        let headDist = hypot(headEnd.x - shaftEnd.x, headEnd.y - shaftEnd.y)
        if headDist > 8 && headDist < shaftDist * 0.55 {
            // Check angle between shaft and head turn
            let v1 = CGPoint(x: shaftEnd.x - shaftStart.x, y: shaftEnd.y - shaftStart.y)
            let v2 = CGPoint(x: headEnd.x - shaftEnd.x, y: headEnd.y - shaftEnd.y)
            let dot = v1.x * v2.x + v1.y * v2.y
            let mag = hypot(v1.x, v1.y) * hypot(v2.x, v2.y)
            guard mag > 0 else { return nil }
            let cosAngle = max(-1, min(1, dot / mag))
            if cosAngle < -0.15 {
                return RecognizedShape(
                    kind: .arrow,
                    startX: shaftStart.x,
                    startY: shaftStart.y,
                    endX: shaftEnd.x,
                    endY: shaftEnd.y
                )
            }
        }
        return nil
    }

    private static func pathLength(_ pts: [CGPoint]) -> CGFloat {
        guard pts.count >= 2 else { return 0 }
        var sum: CGFloat = 0
        for i in 1..<pts.count {
            sum += hypot(pts[i].x - pts[i - 1].x, pts[i].y - pts[i - 1].y)
        }
        return sum
    }

    private static func boundingRect(_ pts: [CGPoint]) -> CGRect {
        guard let first = pts.first else { return .zero }
        var minX = first.x, maxX = first.x, minY = first.y, maxY = first.y
        for p in pts {
            if p.x < minX { minX = p.x }
            if p.x > maxX { maxX = p.x }
            if p.y < minY { minY = p.y }
            if p.y > maxY { maxY = p.y }
        }
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }

    private static func maxDistanceFromLine(_ pts: [CGPoint], start: CGPoint, end: CGPoint) -> CGFloat {
        let dx = end.x - start.x
        let dy = end.y - start.y
        let denom = hypot(dx, dy)
        guard denom > 0.001 else { return 0 }
        var maxDist: CGFloat = 0
        for p in pts {
            let dist = abs(dy * p.x - dx * p.y + end.x * start.y - end.y * start.x) / denom
            if dist > maxDist { maxDist = dist }
        }
        return maxDist
    }

    private static func resample(_ pts: [CGPoint], count: Int) -> [CGPoint] {
        guard pts.count >= 2, count >= 4 else { return pts }
        let total = pathLength(pts)
        let interval = total / CGFloat(count - 1)
        guard interval > 0.01 else { return pts }

        var result: [CGPoint] = [pts[0]]
        var accum: CGFloat = 0
        var source = pts
        var i = 1
        while i < source.count && result.count < count {
            let d = hypot(source[i].x - source[i - 1].x, source[i].y - source[i - 1].y)
            if (accum + d) >= interval && d > 0.0001 {
                let t = (interval - accum) / d
                let q = CGPoint(
                    x: source[i - 1].x + t * (source[i].x - source[i - 1].x),
                    y: source[i - 1].y + t * (source[i].y - source[i - 1].y)
                )
                result.append(q)
                source.insert(q, at: i)
                accum = 0
            } else {
                accum += d
            }
            i += 1
        }
        if result.count < count, let last = pts.last {
            result.append(last)
        }
        return result
    }

    private static func computeCircularity(_ pts: [CGPoint], bounds: CGRect) -> CGFloat {
        guard bounds.width > 0, bounds.height > 0 else { return 1 }
        let cx = bounds.midX
        let cy = bounds.midY
        let rx = bounds.width / 2
        let ry = bounds.height / 2
        var errorSum: CGFloat = 0
        for p in pts {
            let nx = (p.x - cx) / rx
            let ny = (p.y - cy) / ry
            let r = hypot(nx, ny)
            errorSum += abs(r - 1.0)
        }
        return errorSum / CGFloat(max(1, pts.count))
    }

    private static func detectCorners(_ pts: [CGPoint]) -> [CGPoint] {
        guard pts.count >= 12 else { return [] }
        let step = 4
        var angles: [(Int, CGFloat)] = []
        for i in 0..<pts.count {
            let prev = pts[(i - step + pts.count) % pts.count]
            let curr = pts[i]
            let next = pts[(i + step) % pts.count]
            let v1 = CGPoint(x: prev.x - curr.x, y: prev.y - curr.y)
            let v2 = CGPoint(x: next.x - curr.x, y: next.y - curr.y)
            let m = hypot(v1.x, v1.y) * hypot(v2.x, v2.y)
            guard m > 0.001 else { continue }
            let cosA = max(-1, min(1, (v1.x * v2.x + v1.y * v2.y) / m))
            let angle = acos(cosA)
            if angle < 2.22 { // sharper than ~127 deg
                angles.append((i, angle))
            }
        }
        // Suppress non-local minima within window
        var chosen: [Int] = []
        for (idx, ang) in angles.sorted(by: { $0.1 < $1.1 }) {
            let tooClose = chosen.contains { c in
                let d = abs(c - idx)
                return min(d, pts.count - d) < 5
            }
            if !tooClose {
                chosen.append(idx)
            }
        }
        return chosen.sorted().map { pts[$0] }
    }

    private static func isDiamondShape(corners: [CGPoint], bounds: CGRect) -> Bool {
        guard corners.count == 4 else { return false }
        let midTolX = bounds.width * 0.22
        let midTolY = bounds.height * 0.22
        var edgeMidHits = 0
        for c in corners {
            let nearMidX = abs(c.x - bounds.midX) < midTolX
            let nearMidY = abs(c.y - bounds.midY) < midTolY
            if (nearMidX && (abs(c.y - bounds.minY) < midTolY || abs(c.y - bounds.maxY) < midTolY)) ||
               (nearMidY && (abs(c.x - bounds.minX) < midTolX || abs(c.x - bounds.maxX) < midTolX)) {
                edgeMidHits += 1
            }
        }
        return edgeMidHits >= 3
    }

    private static func fillRatio(_ pts: [CGPoint], bounds: CGRect) -> CGFloat {
        guard bounds.width > 0, bounds.height > 0 else { return 0 }
        var sum: CGFloat = 0
        for i in 0..<pts.count {
            let p1 = pts[i]
            let p2 = pts[(i + 1) % pts.count]
            sum += (p1.x * p2.y - p2.x * p1.y)
        }
        let area = abs(sum) * 0.5
        return area / (bounds.width * bounds.height)
    }
}
