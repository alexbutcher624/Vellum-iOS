import SwiftUI
import UIKit
import QuartzCore

/// Active brush/tool configuration passed into the low-latency ink canvas.
struct CanvasToolState: Equatable {
    var tool: EditorTool = .pen
    var brush: BrushType = .fountain
    var colorHex: String = "#2B50EC"
    var width: CGFloat = 3.2
    var opacity: CGFloat = 1.0
    var stabilization: Double = 0.35
    var eraserMode: EraserMode = .stroke
    var eraserWidth: CGFloat = 22
    var selectedShapeKind: ShapeKind = .rectangle
    var tapeColorHex: String = "#C88A2E"
    var activeLayerID: UUID? = nil
    var pencilOnly: Bool = false
    var autoShapeRecognition: Bool = true
    var shapeHoldDuration: Double = 0.42
    var activeRecordingID: UUID? = nil
    var activeRecordingTime: TimeInterval = 0
    var highlightedAudioTime: TimeInterval? = nil
}

struct VellumCanvasView: UIViewRepresentable {
    @Binding var page: NotePage
    var pageSize: CGSize
    var toolState: CanvasToolState
    var rulerState: RulerState
    var pdfBackgroundImage: UIImage?
    var onCommitChange: (NotePage, String) -> Void
    var onSeekAudio: (UUID, TimeInterval) -> Void
    var onLassoActionReady: ([InkStroke], CGRect) -> Void
    var onPencilDoubleTap: () -> Void
    var onPencilSqueeze: () -> Void
    var onUndoGesture: () -> Void
    var onRedoGesture: () -> Void

    func makeUIView(context: Context) -> VellumInkUIView {
        let view = VellumInkUIView()
        view.backgroundColor = .clear
        view.isMultipleTouchEnabled = true
        view.isExclusiveTouch = false
        view.configureInteractions()
        return view
    }

    func updateUIView(_ uiView: VellumInkUIView, context: Context) {
        uiView.pageSize = pageSize
        uiView.toolState = toolState
        uiView.rulerState = rulerState
        uiView.onCommitChange = onCommitChange
        uiView.onSeekAudio = onSeekAudio
        uiView.onLassoActionReady = onLassoActionReady
        uiView.onPencilDoubleTap = onPencilDoubleTap
        uiView.onPencilSqueeze = onPencilSqueeze
        uiView.onUndoGesture = onUndoGesture
        uiView.onRedoGesture = onRedoGesture
        uiView.syncPage(page, pdfBackground: pdfBackgroundImage)
    }
}

final class VellumInkUIView: UIView {
    var page: NotePage = NotePage()
    var pageSize: CGSize = PageOrientation.portrait.logicalSize
    var toolState: CanvasToolState = CanvasToolState()
    var rulerState: RulerState = RulerState()
    var pdfBackgroundImage: UIImage?

    var onCommitChange: ((NotePage, String) -> Void)?
    var onSeekAudio: ((UUID, TimeInterval) -> Void)?
    var onLassoActionReady: (([InkStroke], CGRect) -> Void)?
    var onPencilDoubleTap: (() -> Void)?
    var onPencilSqueeze: (() -> Void)?
    var onUndoGesture: (() -> Void)?
    var onRedoGesture: (() -> Void)?

    // Cached offscreen layer for cool 120Hz ProMotion performance
    private var cachedBitmap: UIImage?
    private var lastCacheHash: Int = 0

    // Live stroke state
    private var activePoints: [StrokePoint] = []
    private var predictedPoints: [StrokePoint] = []
    private var activeShape: RecognizedShape?
    private var activeStartPoint: CGPoint?
    private var strokeStartTime: TimeInterval = 0
    private var smoothedPoint: CGPoint?
    private var shapeHoldTimer: Timer?
    private var lastTouchLocation: CGPoint = .zero
    private var isActiveDrawingTouch = false

    // Lasso state
    private var lassoPath: [CGPoint] = []
    var selectedStrokeIDs: Set<UUID> = []
    private var isDraggingSelection = false
    private var selectionDragStart: CGPoint = .zero
    private var selectionOriginalStrokes: [InkStroke] = []

    // Tape drag state
    private var activeTapeRect: CGRect?

    // Laser pointer ephemeral trail
    private var laserPoints: [(CGPoint, TimeInterval)] = []
    private var laserTimer: Timer?

    // Apple Pencil hover reticle
    private var hoverLocation: CGPoint?

    // MARK: - Setup

    func configureInteractions() {
        let pencilInteraction = UIPencilInteraction()
        pencilInteraction.delegate = self
        addInteraction(pencilInteraction)

        let hover = UIHoverGestureRecognizer(target: self, action: #selector(handleHover(_:)))
        addGestureRecognizer(hover)

        let twoFingerUndo = UITapGestureRecognizer(target: self, action: #selector(handleTwoFingerTap))
        twoFingerUndo.numberOfTouchesRequired = 2
        twoFingerUndo.delaysTouchesBegan = false
        addGestureRecognizer(twoFingerUndo)

        let threeFingerRedo = UITapGestureRecognizer(target: self, action: #selector(handleThreeFingerTap))
        threeFingerRedo.numberOfTouchesRequired = 3
        threeFingerRedo.delaysTouchesBegan = false
        addGestureRecognizer(threeFingerRedo)
    }

    @objc private func handleHover(_ gesture: UIHoverGestureRecognizer) {
        switch gesture.state {
        case .began, .changed:
            hoverLocation = gesture.location(in: self)
        default:
            hoverLocation = nil
        }
        setNeedsDisplay()
    }

    @objc private func handleTwoFingerTap() {
        onUndoGesture?()
    }

    @objc private func handleThreeFingerTap() {
        onRedoGesture?()
    }

    func syncPage(_ newPage: NotePage, pdfBackground: UIImage?) {
        let changedPDF = (pdfBackground !== self.pdfBackgroundImage)
        self.pdfBackgroundImage = pdfBackground

        var hasher = Hasher()
        hasher.combine(newPage.id)
        hasher.combine(newPage.template)
        hasher.combine(newPage.paperTone)
        hasher.combine(newPage.strokes.count)
        hasher.combine(newPage.strokes.last?.id)
        hasher.combine(newPage.strokes.last?.points.count)
        hasher.combine(newPage.layers)
        hasher.combine(newPage.tapes)
        hasher.combine(changedPDF)
        hasher.combine(Int(bounds.width))
        hasher.combine(Int(bounds.height))
        hasher.combine(toolState.highlightedAudioTime.map { Int($0 * 2) })
        let newHash = hasher.finalize()

        self.page = newPage
        if newHash != lastCacheHash {
            lastCacheHash = newHash
            rebuildCache()
            setNeedsDisplay()
        }
    }

    private func rebuildCache() {
        guard bounds.width > 10, bounds.height > 10 else { return }
        let format = UIGraphicsImageRendererFormat()
        format.scale = window?.screen.scale ?? 2.0
        format.opaque = !page.isInfiniteCanvas
        let renderer = UIGraphicsImageRenderer(size: bounds.size, format: format)

        cachedBitmap = renderer.image { ctx in
            let cg = ctx.cgContext
            PaperTemplateRenderer.draw(template: page.template, tone: page.paperTone, in: cg, rect: bounds)

            if let pdf = pdfBackgroundImage {
                let aspect = min(bounds.width / pdf.size.width, bounds.height / pdf.size.height)
                let drawW = pdf.size.width * aspect
                let drawH = pdf.size.height * aspect
                let drawRect = CGRect(x: (bounds.width - drawW) / 2, y: (bounds.height - drawH) / 2, width: drawW, height: drawH)
                pdf.draw(in: drawRect)
            }

            let visibleLayers = page.layers.filter(\.isVisible).sorted(by: { $0.order < $1.order })
            let highlightTime = toolState.highlightedAudioTime
            for layer in visibleLayers {
                let layerStrokes = page.strokes.filter { $0.layerID == layer.id }
                cg.saveGState()
                cg.setAlpha(CGFloat(layer.opacity))
                for stroke in layerStrokes where stroke.brush.isHighlighter {
                    let isSynced = isStrokeNearAudioTime(stroke, audioTime: highlightTime)
                    InkRenderer.draw(stroke: stroke, in: cg, highlighted: isSynced)
                }
                for stroke in layerStrokes where !stroke.brush.isHighlighter {
                    let isSynced = isStrokeNearAudioTime(stroke, audioTime: highlightTime)
                    InkRenderer.draw(stroke: stroke, in: cg, highlighted: isSynced)
                }
                cg.restoreGState()
            }

            // Active Recall Study Tapes
            for tape in page.tapes {
                InkRenderer.drawTape(tape, in: cg)
            }
        }
    }

    private func isStrokeNearAudioTime(_ stroke: InkStroke, audioTime: TimeInterval?) -> Bool {
        guard let audioTime, let t = stroke.audioTimestamp else { return false }
        return abs(t - audioTime) <= 1.2
    }

    // MARK: - Rendering

    override func draw(_ rect: CGRect) {
        guard let cg = UIGraphicsGetCurrentContext() else { return }

        // 1. Blit cached background & committed strokes
        if let bitmap = cachedBitmap {
            bitmap.draw(in: bounds)
        } else {
            PaperTemplateRenderer.draw(template: page.template, tone: page.paperTone, in: cg, rect: bounds)
        }

        // 2. Active stroke + predicted low-latency tail
        if !activePoints.isEmpty {
            let previewPoints = activePoints + predictedPoints
            let previewStroke = InkStroke(
                layerID: currentTargetLayerID(),
                brush: effectiveBrush(),
                colorHex: toolState.colorHex,
                width: effectiveWidth(),
                opacity: effectiveOpacity(),
                points: previewPoints,
                shape: activeShape
            )
            InkRenderer.draw(stroke: previewStroke, in: cg)
        } else if let shape = activeShape {
            let preview = InkStroke(
                layerID: currentTargetLayerID(),
                brush: effectiveBrush(),
                colorHex: toolState.colorHex,
                width: effectiveWidth(),
                opacity: effectiveOpacity(),
                points: [],
                shape: shape
            )
            InkRenderer.draw(stroke: preview, in: cg)
        }

        // 3. Active Recall Tape placement preview
        if let tapeRect = activeTapeRect {
            let preview = TapeItem(x: tapeRect.minX, y: tapeRect.minY, width: tapeRect.width, height: tapeRect.height, colorHex: toolState.tapeColorHex, isRevealed: false, label: "Recall Tape")
            InkRenderer.drawTape(preview, in: cg)
        }

        // 4. Lasso selection polygon
        if lassoPath.count > 1 {
            cg.saveGState()
            cg.setStrokeColor(UIColor(hex: 0x2B50EC).cgColor)
            cg.setLineWidth(1.8)
            cg.setLineDash(phase: 0, lengths: [6, 4])
            cg.beginPath()
            cg.move(to: lassoPath[0])
            for pt in lassoPath.dropFirst() { cg.addLine(to: pt) }
            cg.strokePath()
            cg.restoreGState()
        }

        // 5. Selected stroke bounding highlight
        if !selectedStrokeIDs.isEmpty, let selBox = selectionBoundingBox() {
            cg.saveGState()
            let box = selBox.insetBy(dx: -8, dy: -8)
            UIColor(hex: 0x2B50EC, alpha: 0.06).setFill()
            UIBezierPath(roundedRect: box, cornerRadius: 8).fill()
            UIColor(hex: 0x2B50EC, alpha: 0.85).setStroke()
            let border = UIBezierPath(roundedRect: box, cornerRadius: 8)
            border.lineWidth = 1.6
            border.setLineDash([6, 4], count: 2, phase: 0)
            border.stroke()
            cg.restoreGState()
        }

        // 6. Ephemeral Laser Pointer trail
        if laserPoints.count > 1 {
            let now = CACurrentMediaTime()
            cg.saveGState()
            cg.setLineCap(.round)
            for i in 1..<laserPoints.count {
                let (p0, _) = laserPoints[i - 1]
                let (p1, t1) = laserPoints[i]
                let age = now - t1
                let alpha = max(0, 1.0 - age / 1.1)
                guard alpha > 0.02 else { continue }
                cg.setStrokeColor(UIColor(hex: 0xEF4444, alpha: alpha * 0.45).cgColor)
                cg.setLineWidth(12 * CGFloat(alpha))
                cg.move(to: p0)
                cg.addLine(to: p1)
                cg.strokePath()
                cg.setStrokeColor(UIColor.white.withAlphaComponent(alpha).cgColor)
                cg.setLineWidth(3.5 * CGFloat(alpha))
                cg.move(to: p0)
                cg.addLine(to: p1)
                cg.strokePath()
            }
            cg.restoreGState()
        }

        // 7. Apple Pencil hover reticle
        if let loc = hoverLocation {
            cg.saveGState()
            let r = max(3, (toolState.tool == .eraser ? toolState.eraserWidth : effectiveWidth()) * 0.5)
            cg.setStrokeColor(UIColor(hexString: toolState.colorHex, alpha: 0.55).cgColor)
            cg.setLineWidth(1.2)
            cg.strokeEllipse(in: CGRect(x: loc.x - r, y: loc.y - r, width: r * 2, height: r * 2))
            cg.restoreGState()
        }
    }

    // MARK: - Touch Handling (Low Latency + Palm Rejection)

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }

        // Smart Palm Rejection: ignore finger touches when Apple Pencil-Only is enabled
        if toolState.pencilOnly && touch.type != .pencil && toolState.tool != .pan && toolState.tool != .tape {
            return
        }
        // Pass through in pan/text/sticker modes so SwiftUI ScrollView / overlays handle cleanly
        if toolState.tool == .pan || toolState.tool == .textBox || toolState.tool == .sticker {
            return
        }

        let loc = touch.location(in: self)
        isActiveDrawingTouch = true
        lastTouchLocation = loc
        strokeStartTime = touch.timestamp

        // Tap-to-peek active recall tape regardless of tool if user taps directly on a tape strip
        if toolState.tool != .eraser && toolState.tool != .tape {
            if let tapeIdx = page.tapes.firstIndex(where: { $0.rect.contains(loc) }) {
                page.tapes[tapeIdx].isRevealed.toggle()
                VellumTheme.selectionHaptic()
                commitChange("Toggle Recall Tape")
                isActiveDrawingTouch = false
                return
            }
        }

        // Check if active layer is locked for ink edits
        if isCurrentLayerLocked() && (toolState.tool == .pen || toolState.tool == .highlighter || toolState.tool == .eraser || toolState.tool == .shape) {
            isActiveDrawingTouch = false
            return
        }

        switch toolState.tool {
        case .audioSync:
            handleAudioSeekTap(at: loc)
            isActiveDrawingTouch = false

        case .laser:
            laserPoints.append((loc, CACurrentMediaTime()))
            startLaserTimer()
            setNeedsDisplay()

        case .tape:
            activeStartPoint = loc
            activeTapeRect = CGRect(origin: loc, size: .zero)

        case .lasso:
            if let selBox = selectionBoundingBox(), selBox.insetBy(dx: -12, dy: -12).contains(loc) {
                isDraggingSelection = true
                selectionDragStart = loc
                selectionOriginalStrokes = page.strokes.filter { selectedStrokeIDs.contains($0.id) }
            } else {
                selectedStrokeIDs.removeAll()
                isDraggingSelection = false
                lassoPath = [loc]
            }
            setNeedsDisplay()

        case .eraser:
            erase(at: loc)

        case .shape:
            let snapped = rulerState.snapPointIfClose(loc)
            activeStartPoint = snapped
            activeShape = RecognizedShape(kind: toolState.selectedShapeKind, startX: snapped.x, startY: snapped.y, endX: snapped.x, endY: snapped.y)
            setNeedsDisplay()

        case .pen, .highlighter:
            selectedStrokeIDs.removeAll()
            let snapped = rulerState.snapPointIfClose(loc)
            smoothedPoint = snapped
            activeShape = nil
            activePoints = [makePoint(from: touch, overriddenLocation: snapped)]
            predictedPoints = []
            scheduleShapeHoldCheck()
            setNeedsDisplay()

        default:
            break
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard isActiveDrawingTouch, let touch = touches.first else { return }
        if toolState.pencilOnly && touch.type != .pencil && toolState.tool != .pan && toolState.tool != .tape {
            return
        }

        let loc = touch.location(in: self)

        switch toolState.tool {
        case .laser:
            laserPoints.append((loc, CACurrentMediaTime()))
            setNeedsDisplay()

        case .tape:
            if let start = activeStartPoint {
                activeTapeRect = CGRect(
                    x: min(start.x, loc.x),
                    y: min(start.y, loc.y),
                    width: abs(loc.x - start.x),
                    height: abs(loc.y - start.y)
                )
                setNeedsDisplay()
            }

        case .lasso:
            if isDraggingSelection {
                let dx = loc.x - selectionDragStart.x
                let dy = loc.y - selectionDragStart.y
                for orig in selectionOriginalStrokes {
                    if let idx = page.strokes.firstIndex(where: { $0.id == orig.id }) {
                        page.strokes[idx] = orig.translated(dx: dx, dy: dy)
                    }
                }
                rebuildCache()
            } else {
                lassoPath.append(loc)
            }
            setNeedsDisplay()

        case .eraser:
            let coalesced = event?.coalescedTouches(for: touch) ?? [touch]
            for ct in coalesced {
                erase(at: ct.location(in: self))
            }

        case .shape:
            if let start = activeStartPoint {
                let snapped = rulerState.snapPointIfClose(loc)
                activeShape = RecognizedShape(kind: toolState.selectedShapeKind, startX: start.x, startY: start.y, endX: snapped.x, endY: snapped.y)
                setNeedsDisplay()
            }

        case .pen, .highlighter:
            let coalesced = event?.coalescedTouches(for: touch) ?? [touch]
            let stab = CGFloat(max(0.0, min(0.92, toolState.stabilization)))
            let alpha = 1.0 - (stab * 0.72)

            for ct in coalesced {
                var rawLoc = ct.location(in: self)
                rawLoc = rulerState.snapPointIfClose(rawLoc)
                let smoothed: CGPoint
                if let prev = smoothedPoint {
                    smoothed = CGPoint(
                        x: prev.x + (rawLoc.x - prev.x) * alpha,
                        y: prev.y + (rawLoc.y - prev.y) * alpha
                    )
                } else {
                    smoothed = rawLoc
                }
                smoothedPoint = smoothed
                activePoints.append(makePoint(from: ct, overriddenLocation: smoothed))
            }

            // Hardware predicted touches for ultra-low perceived latency
            if let predicted = event?.predictedTouches(for: touch), activeShape == nil {
                predictedPoints = predicted.map { makePoint(from: $0, overriddenLocation: rulerState.snapPointIfClose($0.location(in: self))) }
            } else {
                predictedPoints = []
            }

            if hypot(loc.x - lastTouchLocation.x, loc.y - lastTouchLocation.y) > 7 {
                lastTouchLocation = loc
                if activeShape == nil {
                    scheduleShapeHoldCheck()
                }
            }
            setNeedsDisplay()

        default:
            break
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        shapeHoldTimer?.invalidate()
        shapeHoldTimer = nil
        predictedPoints = []

        guard isActiveDrawingTouch else { return }
        isActiveDrawingTouch = false

        switch toolState.tool {
        case .tape:
            if let r = activeTapeRect, r.width > 18 && r.height > 12 {
                let tape = TapeItem(x: r.minX, y: r.minY, width: r.width, height: r.height, colorHex: toolState.tapeColorHex, isRevealed: false, label: "Tap to reveal")
                page.tapes.append(tape)
                VellumTheme.lightImpact()
                commitChange("Add Recall Tape")
            }
            activeTapeRect = nil
            activeStartPoint = nil
            setNeedsDisplay()

        case .lasso:
            if isDraggingSelection {
                isDraggingSelection = false
                commitChange("Move Selection")
            } else if lassoPath.count > 3 {
                selectStrokesInside(polygon: lassoPath)
                lassoPath = []
            } else {
                lassoPath = []
            }
            setNeedsDisplay()

        case .eraser:
            commitChange("Erase")

        case .shape:
            if let shape = activeShape, hypot(shape.endX - shape.startX, shape.endY - shape.startY) > 6 {
                let stroke = InkStroke(
                    layerID: currentTargetLayerID(),
                    brush: effectiveBrush(),
                    colorHex: toolState.colorHex,
                    width: effectiveWidth(),
                    opacity: effectiveOpacity(),
                    points: [],
                    shape: shape,
                    audioRecordingID: toolState.activeRecordingID,
                    audioTimestamp: toolState.activeRecordingID != nil ? toolState.activeRecordingTime : nil
                )
                page.strokes.append(stroke)
                VellumTheme.softImpact()
                commitChange("Add Shape")
            }
            activeShape = nil
            activeStartPoint = nil
            setNeedsDisplay()

        case .pen, .highlighter:
            if !activePoints.isEmpty || activeShape != nil {
                let stroke = InkStroke(
                    layerID: currentTargetLayerID(),
                    brush: effectiveBrush(),
                    colorHex: toolState.colorHex,
                    width: effectiveWidth(),
                    opacity: effectiveOpacity(),
                    points: activeShape == nil ? activePoints : [],
                    shape: activeShape,
                    audioRecordingID: toolState.activeRecordingID,
                    audioTimestamp: toolState.activeRecordingID != nil ? toolState.activeRecordingTime : nil
                )
                page.strokes.append(stroke)
                commitChange("Draw Stroke")
            }
            activePoints = []
            activeShape = nil
            smoothedPoint = nil
            setNeedsDisplay()

        default:
            break
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        shapeHoldTimer?.invalidate()
        activePoints = []
        predictedPoints = []
        activeShape = nil
        activeTapeRect = nil
        lassoPath = []
        isActiveDrawingTouch = false
        setNeedsDisplay()
    }

    // MARK: - Smart Shape Hold-to-Snap

    private func scheduleShapeHoldCheck() {
        shapeHoldTimer?.invalidate()
        guard toolState.autoShapeRecognition, activePoints.count >= 6 else { return }
        shapeHoldTimer = Timer.scheduledTimer(withTimeInterval: toolState.shapeHoldDuration, repeats: false) { [weak self] _ in
            guard let self, !self.activePoints.isEmpty else { return }
            if let recognized = ShapeRecognizer.recognize(points: self.activePoints) {
                self.activeShape = recognized
                self.predictedPoints = []
                VellumTheme.lightImpact()
                self.setNeedsDisplay()
            }
        }
    }

    // MARK: - Eraser Engine (Whole Stroke + Partial Geometric Split + Highlighter-Only)

    private func erase(at point: CGPoint) {
        let radius = max(8, toolState.eraserWidth * 0.65)
        var didModify = false

        // Erase tape if tapped directly with eraser
        if let tapeIdx = page.tapes.firstIndex(where: { $0.rect.insetBy(dx: -6, dy: -6).contains(point) }) {
            page.tapes.remove(at: tapeIdx)
            rebuildCache()
            setNeedsDisplay()
            return
        }

        var updatedStrokes: [InkStroke] = []
        let targetLayer = toolState.activeLayerID

        for stroke in page.strokes {
            if let t = targetLayer, stroke.layerID != t {
                updatedStrokes.append(stroke)
                continue
            }
            if toolState.eraserMode == .highlighterOnly && !stroke.brush.isHighlighter {
                updatedStrokes.append(stroke)
                continue
            }
            guard stroke.boundingBox.insetBy(dx: -radius, dy: -radius).contains(point) else {
                updatedStrokes.append(stroke)
                continue
            }

            if let shape = stroke.shape {
                if shape.rect.insetBy(dx: -radius, dy: -radius).contains(point) {
                    didModify = true
                    continue
                }
                updatedStrokes.append(stroke)
                continue
            }

            if toolState.eraserMode == .stroke || toolState.eraserMode == .highlighterOnly {
                let hit = stroke.points.contains { hypot($0.x - point.x, $0.y - point.y) <= radius + stroke.width * 0.5 }
                if hit {
                    didModify = true
                    continue
                }
                updatedStrokes.append(stroke)
            } else {
                // Partial geometric eraser: split stroke into remaining surviving segments!
                var currentSegment: [StrokePoint] = []
                var splitOccurred = false
                for p in stroke.points {
                    if hypot(p.x - point.x, p.y - point.y) <= radius {
                        splitOccurred = true
                        if currentSegment.count >= 2 {
                            var segStroke = stroke
                            segStroke.id = UUID()
                            segStroke.points = currentSegment
                            updatedStrokes.append(segStroke)
                        }
                        currentSegment = []
                    } else {
                        currentSegment.append(p)
                    }
                }
                if splitOccurred {
                    didModify = true
                    if currentSegment.count >= 2 {
                        var segStroke = stroke
                        segStroke.id = UUID()
                        segStroke.points = currentSegment
                        updatedStrokes.append(segStroke)
                    }
                } else {
                    updatedStrokes.append(stroke)
                }
            }
        }

        if didModify {
            page.strokes = updatedStrokes
            rebuildCache()
            setNeedsDisplay()
        }
    }

    // MARK: - Lasso Selection

    private func selectStrokesInside(polygon: [CGPoint]) {
        var ids: Set<UUID> = []
        for stroke in page.strokes {
            let inside: Bool
            if let shape = stroke.shape {
                let center = CGPoint(x: shape.rect.midX, y: shape.rect.midY)
                inside = pointInPolygon(center, polygon: polygon)
            } else {
                let hits = stroke.points.filter { pointInPolygon($0.cgPoint, polygon: polygon) }
                inside = !stroke.points.isEmpty && (Double(hits.count) / Double(stroke.points.count)) > 0.35
            }
            if inside {
                ids.insert(stroke.id)
            }
        }
        selectedStrokeIDs = ids
        if !ids.isEmpty, let box = selectionBoundingBox() {
            let selected = page.strokes.filter { ids.contains($0.id) }
            onLassoActionReady?(selected, box)
        }
    }

    private func selectionBoundingBox() -> CGRect? {
        let selected = page.strokes.filter { selectedStrokeIDs.contains($0.id) }
        guard let first = selected.first else { return nil }
        var union = first.boundingBox
        for s in selected.dropFirst() {
            union = union.union(s.boundingBox)
        }
        return union
    }

    private func pointInPolygon(_ pt: CGPoint, polygon: [CGPoint]) -> Bool {
        var inside = false
        var j = polygon.count - 1
        for i in 0..<polygon.count {
            let pi = polygon[i]
            let pj = polygon[j]
            if ((pi.y > pt.y) != (pj.y > pt.y)) &&
               (pt.x < (pj.x - pi.x) * (pt.y - pi.y) / max(0.0001, pj.y - pi.y) + pi.x) {
                inside.toggle()
            }
            j = i
        }
        return inside
    }

    // MARK: - Audio Seek

    private func handleAudioSeekTap(at point: CGPoint) {
        let hit = page.strokes.last { stroke in
            guard stroke.audioRecordingID != nil, stroke.audioTimestamp != nil else { return false }
            return stroke.boundingBox.insetBy(dx: -16, dy: -16).contains(point)
        }
        if let stroke = hit, let recID = stroke.audioRecordingID, let ts = stroke.audioTimestamp {
            VellumTheme.selectionHaptic()
            onSeekAudio?(recID, ts)
        }
    }

    // MARK: - Laser Pointer Timer

    private func startLaserTimer() {
        laserTimer?.invalidate()
        laserTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            let now = CACurrentMediaTime()
            self.laserPoints.removeAll { now - $0.1 > 1.1 }
            if self.laserPoints.isEmpty {
                self.laserTimer?.invalidate()
                self.laserTimer = nil
            }
            self.setNeedsDisplay()
        }
    }

    // MARK: - Helpers

    private func currentTargetLayerID() -> UUID {
        if let active = toolState.activeLayerID, page.layers.contains(where: { $0.id == active }) {
            return active
        }
        return page.layers.first?.id ?? UUID()
    }

    private func isCurrentLayerLocked() -> Bool {
        guard let active = page.layers.first(where: { $0.id == currentTargetLayerID() }) else { return false }
        return active.isLocked
    }

    private func effectiveBrush() -> BrushType {
        toolState.tool == .highlighter ? .highlighter : toolState.brush
    }

    private func effectiveWidth() -> CGFloat {
        toolState.tool == .highlighter ? max(12, toolState.width) : toolState.width
    }

    private func effectiveOpacity() -> CGFloat {
        toolState.tool == .highlighter ? min(0.55, toolState.opacity) : toolState.opacity
    }

    private func makePoint(from touch: UITouch, overriddenLocation: CGPoint) -> StrokePoint {
        let force: CGFloat
        if touch.maximumPossibleForce > 0 {
            force = max(0.08, min(1.0, touch.force / touch.maximumPossibleForce))
        } else {
            force = 0.5
        }
        var roll: CGFloat = 0
        if #available(iOS 17.5, *) {
            roll = touch.rollAngle
        }
        return StrokePoint(
            x: overriddenLocation.x,
            y: overriddenLocation.y,
            force: force,
            altitude: touch.altitudeAngle,
            azimuth: touch.azimuthAngle(in: self),
            roll: roll,
            timestamp: touch.timestamp - strokeStartTime
        )
    }

    private func commitChange(_ actionName: String) {
        page.modifiedAt = Date()
        rebuildCache()
        onCommitChange?(page, actionName)
    }
}

extension VellumInkUIView: UIPencilInteractionDelegate {
    func pencilInteractionDidTap(_ interaction: UIPencilInteraction) {
        onPencilDoubleTap?()
    }

    @available(iOS 17.5, *)
    func pencilInteraction(_ interaction: UIPencilInteraction, didReceiveSqueeze squeeze: UIPencilInteraction.Squeeze) {
        if squeeze.phase == .ended {
            onPencilSqueeze?()
        }
    }
}
