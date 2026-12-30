import SwiftUI
import UIKit
import QuartzCore

/// Active tool & stylus configuration passed into the dual-layer UIScrollView ink engine.
struct CanvasToolState: Equatable {
    var tool: EditorTool = .pen
    var brush: BrushType = .fountain
    var colorHex: String = "#2648E5"
    var width: CGFloat = 3.0
    var opacity: CGFloat = 1.0
    var stabilization: Double = 0.30
    var eraserMode: EraserMode = .stroke
    var eraserWidth: CGFloat = 22
    var selectedShapeKind: ShapeKind = .rectangle
    var shapeFilled: Bool = false
    var tapeColorHex: String = "#B87B22"
    var activeLayerID: UUID? = nil
    var stylusInputMode: StylusInputMode = .allStyluses
    var simulateVelocityPressure: Bool = true
    var palmMaxRadius: CGFloat = 22.0
    var autoShapeRecognition: Bool = true
    var shapeHoldDuration: Double = 0.42
    var scribbleToErase: Bool = true
    var activeRecordingID: UUID? = nil
    var activeRecordingTime: TimeInterval = 0
    var highlightedAudioTime: TimeInterval? = nil
}

/// High-performance native UIScrollView-backed canvas controller hosting:
/// - Smooth momentum pinch-to-zoom (0.4x – 5.0x) and 2-finger pan (never steals generic stylus strokes!)
/// - Dual-layer ink rendering (cached committed vector layer + 120Hz live stroke overlay)
/// - Full support for Apple Pencil AND ALL generic active/passive styluses (with smart majorRadius palm guard & velocity pressure!)
struct VellumCanvasScrollView<OverlayContent: View>: UIViewRepresentable {
    @Binding var page: NotePage
    var pageSize: CGSize
    var toolState: CanvasToolState
    var rulerState: RulerState
    var pdfBackgroundImage: UIImage?
    @Binding var currentZoomScale: CGFloat
    var requestedZoomScale: CGFloat?
    var onZoomRequestHandled: () -> Void
    var onCommitChange: (NotePage, String) -> Void
    var onSeekAudio: (UUID, TimeInterval) -> Void
    var onLassoActionReady: ([InkStroke], CGRect) -> Void
    var onPencilDoubleTap: () -> Void
    var onPencilSqueeze: () -> Void
    var onUndoGesture: () -> Void
    var onRedoGesture: () -> Void
    var onCanvasTap: ((CGPoint) -> Void)?
    @ViewBuilder var overlayContent: () -> OverlayContent

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> UIScrollView {
        let scrollView = UIScrollView()
        scrollView.delegate = context.coordinator
        scrollView.backgroundColor = .clear
        scrollView.minimumZoomScale = 0.4
        scrollView.maximumZoomScale = 5.0
        scrollView.bouncesZoom = true
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.showsVerticalScrollIndicator = false
        scrollView.delaysContentTouches = false
        scrollView.canCancelContentTouches = false
        scrollView.decelerationRate = .normal
        scrollView.contentInsetAdjustmentBehavior = .never

        // Host container sized to pageSize
        let container = UIView(frame: CGRect(origin: .zero, size: pageSize))
        container.backgroundColor = .clear
        container.layer.cornerRadius = 6
        container.layer.shadowColor = UIColor.black.cgColor
        container.layer.shadowOpacity = 0.16
        container.layer.shadowRadius = 22
        container.layer.shadowOffset = CGSize(width: 0, height: 10)

        let inkView = VellumInkUIView(frame: CGRect(origin: .zero, size: pageSize))
        inkView.backgroundColor = .clear
        inkView.isMultipleTouchEnabled = true
        inkView.layer.cornerRadius = 6
        inkView.layer.masksToBounds = true
        inkView.configureInteractions()
        container.addSubview(inkView)

        let hosting = UIHostingController(rootView: overlayContent())
        hosting.view.backgroundColor = .clear
        hosting.view.frame = CGRect(origin: .zero, size: pageSize)
        hosting.view.isUserInteractionEnabled = true
        container.addSubview(hosting.view)

        scrollView.addSubview(container)
        scrollView.contentSize = pageSize

        context.coordinator.scrollView = scrollView
        context.coordinator.containerView = container
        context.coordinator.inkView = inkView
        context.coordinator.overlayHosting = hosting

        return scrollView
    }

    func updateUIView(_ scrollView: UIScrollView, context: Context) {
        context.coordinator.parent = self

        guard let container = context.coordinator.containerView,
              let inkView = context.coordinator.inkView,
              let hosting = context.coordinator.overlayHosting else { return }

        // Resize if orientation/canvas changed
        if container.bounds.size != pageSize {
            container.bounds = CGRect(origin: .zero, size: pageSize)
            inkView.frame = CGRect(origin: .zero, size: pageSize)
            hosting.view.frame = CGRect(origin: .zero, size: pageSize)
            scrollView.contentSize = CGSize(width: pageSize.width * scrollView.zoomScale, height: pageSize.height * scrollView.zoomScale)
        }

        // Configure scroll pan gesture so single-stylus / finger drawing NEVER gets hijacked!
        let requiresSingleFingerScroll = (toolState.tool == .pan || toolState.stylusInputMode == .applePencilOnly)
        scrollView.panGestureRecognizer.minimumNumberOfTouches = requiresSingleFingerScroll ? 1 : 2
        scrollView.panGestureRecognizer.allowedTouchTypes = toolState.stylusInputMode == .applePencilOnly
            ? [NSNumber(value: UITouch.TouchType.direct.rawValue)]
            : [NSNumber(value: UITouch.TouchType.direct.rawValue)]

        // Disable overlay hit-testing when actively drawing/erasing/lassoing/taping so ink reaches canvas smoothly
        let overlayInteractive = (toolState.tool == .pan || toolState.tool == .textBox || toolState.tool == .sticker)
        hosting.view.isUserInteractionEnabled = overlayInteractive
        hosting.rootView = overlayContent()

        inkView.pageSize = pageSize
        inkView.toolState = toolState
        inkView.rulerState = rulerState
        inkView.onCommitChange = onCommitChange
        inkView.onSeekAudio = onSeekAudio
        inkView.onLassoActionReady = onLassoActionReady
        inkView.onPencilDoubleTap = onPencilDoubleTap
        inkView.onPencilSqueeze = onPencilSqueeze
        inkView.onUndoGesture = onUndoGesture
        inkView.onRedoGesture = onRedoGesture
        inkView.onCanvasTap = onCanvasTap
        inkView.syncPage(page, pdfBackground: pdfBackgroundImage, zoomScale: scrollView.zoomScale)

        // Initial fit-to-width centering once laid out
        if !context.coordinator.didInitialFit && scrollView.bounds.width > 50 {
            context.coordinator.didInitialFit = true
            let fit = min((scrollView.bounds.width - 32) / max(1, pageSize.width), 1.15)
            let clamped = max(scrollView.minimumZoomScale, min(scrollView.maximumZoomScale, fit))
            scrollView.setZoomScale(clamped, animated: false)
            context.coordinator.centerContent(in: scrollView)
            DispatchQueue.main.async {
                self.currentZoomScale = clamped
            }
        }

        // External zoom reset / button request
        if let req = requestedZoomScale {
            let clamped = max(scrollView.minimumZoomScale, min(scrollView.maximumZoomScale, req))
            scrollView.setZoomScale(clamped, animated: true)
            DispatchQueue.main.async {
                self.currentZoomScale = clamped
                self.onZoomRequestHandled()
            }
        }
    }

    final class Coordinator: NSObject, UIScrollViewDelegate {
        var parent: VellumCanvasScrollView
        weak var scrollView: UIScrollView?
        weak var containerView: UIView?
        weak var inkView: VellumInkUIView?
        var overlayHosting: UIHostingController<OverlayContent>?
        var didInitialFit = false

        init(parent: VellumCanvasScrollView) {
            self.parent = parent
        }

        func viewForZooming(in scrollView: UIScrollView) -> UIView? {
            containerView
        }

        func scrollViewDidZoom(_ scrollView: UIScrollView) {
            centerContent(in: scrollView)
            let z = scrollView.zoomScale
            DispatchQueue.main.async {
                if abs(self.parent.currentZoomScale - z) > 0.01 {
                    self.parent.currentZoomScale = z
                }
            }
        }

        func scrollViewDidEndZooming(_ scrollView: UIScrollView, with view: UIView?, atScale scale: CGFloat) {
            // Re-render crisp high-DPI cache at settled zoom level
            inkView?.refreshForZoom(scale)
        }

        func centerContent(in scrollView: UIScrollView) {
            guard let container = containerView else { return }
            let offsetX = max((scrollView.bounds.width - scrollView.contentSize.width) * 0.5, 16)
            let offsetY = max((scrollView.bounds.height - scrollView.contentSize.height) * 0.5, 16)
            container.center = CGPoint(
                x: scrollView.contentSize.width * 0.5 + offsetX,
                y: scrollView.contentSize.height * 0.5 + offsetY
            )
            scrollView.contentInset = UIEdgeInsets(top: 16, left: 16, bottom: 96, right: 16)
        }
    }
}

/// Transparent 120Hz live-stroke overlay so writing never redraws committed strokes.
private final class VellumLiveOverlayView: UIView {
    weak var owner: VellumInkUIView?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
        isUserInteractionEnabled = false
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not implemented") }

    override func draw(_ rect: CGRect) {
        guard let owner, let cg = UIGraphicsGetCurrentContext() else { return }
        owner.drawLiveOverlay(in: cg)
    }
}

/// Dual-layer UIKit Ink Engine supporting Apple Pencil AND ALL generic styluses.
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
    var onCanvasTap: ((CGPoint) -> Void)?

    private let liveOverlay = VellumLiveOverlayView(frame: .zero)

    // Committed vector cache
    private var cachedBitmap: UIImage?
    private var lastCacheKey: String = ""
    private var renderedZoomScale: CGFloat = 1.0

    // Active touch tracking (prevents palm hijacking generic stylus!)
    private weak var activeTouch: UITouch?
    private var activePoints: [StrokePoint] = []
    private var predictedPoints: [StrokePoint] = []
    private var activeShape: RecognizedShape?
    private var activeStartPoint: CGPoint?
    private var strokeStartTime: TimeInterval = 0
    private var smoothedPoint: CGPoint?
    private var prevRawPoint: CGPoint?
    private var prevTimestamp: TimeInterval = 0
    private var shapeHoldTimer: Timer?
    private var lastMoveForHold: CGPoint = .zero

    // Lasso state
    private var lassoPath: [CGPoint] = []
    var selectedStrokeIDs: Set<UUID> = []
    private var isDraggingSelection = false
    private var selectionDragStart: CGPoint = .zero
    private var selectionOriginalStrokes: [InkStroke] = []

    // Tape placement preview
    private var activeTapeRect: CGRect?

    // Laser trail
    private var laserPoints: [(CGPoint, TimeInterval)] = []
    private var laserTimer: Timer?

    // Hover reticle
    private var hoverLocation: CGPoint?

    // Eraser dirty commit flag
    private var eraserModified = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        liveOverlay.frame = bounds
        liveOverlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        liveOverlay.owner = self
        addSubview(liveOverlay)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not implemented") }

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
        case .began, .changed: hoverLocation = gesture.location(in: self)
        default: hoverLocation = nil
        }
        liveOverlay.setNeedsDisplay()
    }

    @objc private func handleTwoFingerTap() { onUndoGesture?() }
    @objc private func handleThreeFingerTap() { onRedoGesture?() }

    func refreshForZoom(_ scale: CGFloat) {
        let bucket = min(3.0, max(1.0, (scale * 2.0).rounded() / 2.0))
        if abs(bucket - renderedZoomScale) >= 0.5 {
            renderedZoomScale = bucket
            rebuildCache()
            setNeedsDisplay()
        }
    }

    func syncPage(_ newPage: NotePage, pdfBackground: UIImage?, zoomScale: CGFloat) {
        // Don't clobber active stroke / lasso drag mid-touch!
        if activeTouch != nil { return }

        let pdfChanged = (pdfBackground !== self.pdfBackgroundImage)
        self.pdfBackgroundImage = pdfBackground
        let audioBucket = toolState.highlightedAudioTime.map { Int($0 * 2) } ?? -1
        let layerKey = newPage.layers.map { "\($0.id.uuidString):\($0.isVisible):\($0.opacity):\($0.order)" }.joined(separator: "|")
        let key = "\(newPage.id.uuidString)-\(newPage.revision)-\(newPage.strokes.count)-\(newPage.template.rawValue)-\(newPage.paperTone.rawValue)-\(newPage.tapes.count)-\(newPage.tapes.map(\.isRevealed))-\(layerKey)-\(audioBucket)-\(Int(bounds.width))x\(Int(bounds.height))-\(pdfChanged)"

        self.page = newPage
        if key != lastCacheKey {
            lastCacheKey = key
            rebuildCache()
            setNeedsDisplay()
            liveOverlay.setNeedsDisplay()
        }
    }

    private func rebuildCache() {
        guard bounds.width > 10, bounds.height > 10 else { return }
        let baseScale = window?.screen.scale ?? 2.0
        let renderScale = min(3.5, max(baseScale, baseScale * min(1.5, renderedZoomScale)))
        let format = UIGraphicsImageRendererFormat()
        format.scale = renderScale
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: bounds.size, format: format)

        cachedBitmap = renderer.image { ctx in
            let cg = ctx.cgContext
            PaperTemplateRenderer.draw(template: page.template, tone: page.paperTone, in: cg, rect: bounds)

            if let pdf = pdfBackgroundImage {
                let aspect = min(bounds.width / max(1, pdf.size.width), bounds.height / max(1, pdf.size.height))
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
                    InkRenderer.draw(stroke: stroke, in: cg, highlighted: isStrokeNearAudioTime(stroke, audioTime: highlightTime))
                }
                for stroke in layerStrokes where !stroke.brush.isHighlighter {
                    InkRenderer.draw(stroke: stroke, in: cg, highlighted: isStrokeNearAudioTime(stroke, audioTime: highlightTime))
                }
                cg.restoreGState()
            }

            for tape in page.tapes {
                InkRenderer.drawTape(tape, in: cg)
            }
        }
    }

    private func isStrokeNearAudioTime(_ stroke: InkStroke, audioTime: TimeInterval?) -> Bool {
        guard let audioTime, let t = stroke.audioTimestamp else { return false }
        return abs(t - audioTime) <= 1.2
    }

    override func draw(_ rect: CGRect) {
        guard let cg = UIGraphicsGetCurrentContext() else { return }
        if let bitmap = cachedBitmap {
            bitmap.draw(in: bounds)
        } else {
            PaperTemplateRenderer.draw(template: page.template, tone: page.paperTone, in: cg, rect: bounds)
        }
    }

    fileprivate func drawLiveOverlay(in cg: CGContext) {
        // Active stroke + low-latency predicted tail
        if !activePoints.isEmpty {
            let previewPoints = activeShape == nil ? (activePoints + predictedPoints) : []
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

        // Recall Tape preview
        if let tapeRect = activeTapeRect {
            let preview = TapeItem(x: tapeRect.minX, y: tapeRect.minY, width: tapeRect.width, height: tapeRect.height, colorHex: toolState.tapeColorHex, isRevealed: false, label: "Tap to reveal")
            InkRenderer.drawTape(preview, in: cg)
        }

        // Lasso polygon
        if lassoPath.count > 1 {
            cg.saveGState()
            cg.setStrokeColor(UIColor(hex: 0x2648E5).cgColor)
            cg.setLineWidth(2.0)
            cg.setLineDash(phase: 0, lengths: [6, 4])
            cg.beginPath()
            cg.move(to: lassoPath[0])
            for pt in lassoPath.dropFirst() { cg.addLine(to: pt) }
            cg.strokePath()
            cg.restoreGState()
        }

        // Selected strokes outline
        if !selectedStrokeIDs.isEmpty, let selBox = selectionBoundingBox() {
            cg.saveGState()
            let box = selBox.insetBy(dx: -10, dy: -10)
            UIColor(hex: 0x2648E5, alpha: 0.06).setFill()
            UIBezierPath(roundedRect: box, cornerRadius: 10).fill()
            UIColor(hex: 0x2648E5, alpha: 0.85).setStroke()
            let border = UIBezierPath(roundedRect: box, cornerRadius: 10)
            border.lineWidth = 1.6
            border.setLineDash([6, 4], count: 2, phase: 0)
            border.stroke()
            cg.restoreGState()
        }

        // Ephemeral laser pointer trail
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
                cg.setLineWidth(14 * CGFloat(alpha))
                cg.move(to: p0); cg.addLine(to: p1); cg.strokePath()
                cg.setStrokeColor(UIColor.white.withAlphaComponent(alpha).cgColor)
                cg.setLineWidth(4.0 * CGFloat(alpha))
                cg.move(to: p0); cg.addLine(to: p1); cg.strokePath()
            }
            cg.restoreGState()
        }

        // Hover / cursor preview
        if let loc = hoverLocation {
            cg.saveGState()
            let r = max(3, (toolState.tool == .eraser ? toolState.eraserWidth : effectiveWidth()) * 0.5)
            cg.setStrokeColor(UIColor(hexString: toolState.colorHex, alpha: 0.6).cgColor)
            cg.setLineWidth(1.4)
            cg.strokeEllipse(in: CGRect(x: loc.x - r, y: loc.y - r, width: r * 2, height: r * 2))
            cg.restoreGState()
        }
    }

    // MARK: - Universal Stylus + Smart Palm Rejection Filter

    private func isAcceptedDrawingTouch(_ touch: UITouch) -> Bool {
        // Always accept genuine Apple Pencil
        if touch.type == .pencil { return true }

        switch toolState.stylusInputMode {
        case .applePencilOnly:
            return false
        case .genericPalmGuard:
            // Generic active/passive styluses report `.direct` with a small nib majorRadius (~3–14pt),
            // whereas a resting palm reports a wide contact blob (typically 20–60+ pt).
            if touch.majorRadius > toolState.palmMaxRadius {
                return false
            }
            return true
        case .allStyluses:
            return true
        }
    }

    private func pickBestTouch(from touches: Set<UITouch>) -> UITouch? {
        // Prefer Apple Pencil over everything else, then narrowest radius (stylus tip over palm!)
        if let pencil = touches.first(where: { $0.type == .pencil }) { return pencil }
        let accepted = touches.filter { isAcceptedDrawingTouch($0) }
        return accepted.min(by: { $0.majorRadius < $1.majorRadius })
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        // Allow multiple touches to cancel drawing ONLY if two wide direct touches land for pinch-zoom
        if activeTouch != nil, let incoming = touches.first, incoming.type == .pencil, activeTouch?.type != .pencil {
            // Stylus tip overrides resting palm immediately!
            activeTouch = nil
            activePoints = []
            predictedPoints = []
        }

        guard activeTouch == nil, let touch = pickBestTouch(from: touches) else { return }

        if toolState.tool == .pan || toolState.tool == .textBox || toolState.tool == .sticker {
            onCanvasTap?(touch.location(in: self))
            return
        }

        let loc = touch.location(in: self)
        activeTouch = touch
        lastMoveForHold = loc
        prevRawPoint = loc
        prevTimestamp = touch.timestamp
        strokeStartTime = touch.timestamp
        eraserModified = false

        // Tap-to-peek active recall tape regardless of tool (except eraser/tape creation)
        if toolState.tool != .eraser && toolState.tool != .tape {
            if let tapeIdx = page.tapes.firstIndex(where: { $0.rect.contains(loc) }) {
                page.tapes[tapeIdx].isRevealed.toggle()
                VellumTheme.selectionHaptic()
                commitChange("Toggle Recall Tape")
                activeTouch = nil
                return
            }
        }

        if isCurrentLayerLocked() && [.pen, .highlighter, .eraser, .shape].contains(toolState.tool) {
            activeTouch = nil
            return
        }

        switch toolState.tool {
        case .audioSync:
            handleAudioSeekTap(at: loc)
            activeTouch = nil

        case .laser:
            laserPoints.append((loc, CACurrentMediaTime()))
            startLaserTimer()
            liveOverlay.setNeedsDisplay()

        case .tape:
            activeStartPoint = loc
            activeTapeRect = CGRect(origin: loc, size: .zero)
            liveOverlay.setNeedsDisplay()

        case .lasso:
            if let selBox = selectionBoundingBox(), selBox.insetBy(dx: -14, dy: -14).contains(loc) {
                isDraggingSelection = true
                selectionDragStart = loc
                selectionOriginalStrokes = page.strokes.filter { selectedStrokeIDs.contains($0.id) }
            } else {
                selectedStrokeIDs.removeAll()
                isDraggingSelection = false
                lassoPath = [loc]
            }
            liveOverlay.setNeedsDisplay()

        case .eraser:
            erase(at: loc)

        case .shape:
            let snapped = rulerState.snapPointIfClose(loc)
            activeStartPoint = snapped
            activeShape = RecognizedShape(kind: toolState.selectedShapeKind, startX: snapped.x, startY: snapped.y, endX: snapped.x, endY: snapped.y, filled: toolState.shapeFilled)
            liveOverlay.setNeedsDisplay()

        case .pen, .highlighter:
            selectedStrokeIDs.removeAll()
            let snapped = rulerState.snapPointIfClose(loc)
            smoothedPoint = snapped
            activeShape = nil
            activePoints = [makePoint(from: touch, overriddenLocation: snapped, prevPoint: nil, prevTime: touch.timestamp)]
            predictedPoints = []
            scheduleShapeHoldCheck()
            liveOverlay.setNeedsDisplay()

        default:
            break
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let current = activeTouch, touches.contains(current) else { return }
        let loc = current.location(in: self)

        switch toolState.tool {
        case .laser:
            laserPoints.append((loc, CACurrentMediaTime()))
            liveOverlay.setNeedsDisplay()

        case .tape:
            if let start = activeStartPoint {
                activeTapeRect = CGRect(x: min(start.x, loc.x), y: min(start.y, loc.y), width: abs(loc.x - start.x), height: abs(loc.y - start.y))
                liveOverlay.setNeedsDisplay()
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
                setNeedsDisplay()
            } else {
                lassoPath.append(loc)
            }
            liveOverlay.setNeedsDisplay()

        case .eraser:
            let coalesced = event?.coalescedTouches(for: current) ?? [current]
            for ct in coalesced { erase(at: ct.location(in: self)) }

        case .shape:
            if let start = activeStartPoint {
                let snapped = rulerState.snapPointIfClose(loc)
                activeShape = RecognizedShape(kind: toolState.selectedShapeKind, startX: start.x, startY: start.y, endX: snapped.x, endY: snapped.y, filled: toolState.shapeFilled)
                liveOverlay.setNeedsDisplay()
            }

        case .pen, .highlighter:
            let coalesced = event?.coalescedTouches(for: current) ?? [current]
            let stab = CGFloat(max(0.0, min(0.92, toolState.stabilization)))
            let alpha = 1.0 - (stab * 0.72)

            for ct in coalesced {
                var rawLoc = ct.location(in: self)
                rawLoc = rulerState.snapPointIfClose(rawLoc)
                let smoothed: CGPoint
                if let prev = smoothedPoint {
                    smoothed = CGPoint(x: prev.x + (rawLoc.x - prev.x) * alpha, y: prev.y + (rawLoc.y - prev.y) * alpha)
                } else {
                    smoothed = rawLoc
                }
                smoothedPoint = smoothed
                activePoints.append(makePoint(from: ct, overriddenLocation: smoothed, prevPoint: prevRawPoint, prevTime: prevTimestamp))
                prevRawPoint = rawLoc
                prevTimestamp = ct.timestamp
            }

            if let predicted = event?.predictedTouches(for: current), activeShape == nil {
                predictedPoints = predicted.map {
                    makePoint(from: $0, overriddenLocation: rulerState.snapPointIfClose($0.location(in: self)), prevPoint: prevRawPoint, prevTime: prevTimestamp)
                }
            } else {
                predictedPoints = []
            }

            if hypot(loc.x - lastMoveForHold.x, loc.y - lastMoveForHold.y) > 7 {
                lastMoveForHold = loc
                if activeShape == nil { scheduleShapeHoldCheck() }
            }
            liveOverlay.setNeedsDisplay()

        default:
            break
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        shapeHoldTimer?.invalidate()
        shapeHoldTimer = nil
        predictedPoints = []

        guard let current = activeTouch, touches.contains(current) else { return }
        activeTouch = nil

        switch toolState.tool {
        case .tape:
            if let r = activeTapeRect, r.width > 18 && r.height > 12 {
                page.tapes.append(TapeItem(x: r.minX, y: r.minY, width: r.width, height: r.height, colorHex: toolState.tapeColorHex, isRevealed: false, label: "Tap to reveal"))
                VellumTheme.lightImpact()
                commitChange("Add Recall Tape")
            }
            activeTapeRect = nil; activeStartPoint = nil
            liveOverlay.setNeedsDisplay()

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
            liveOverlay.setNeedsDisplay()

        case .eraser:
            if eraserModified {
                commitChange("Erase")
                eraserModified = false
            }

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
            activeShape = nil; activeStartPoint = nil
            liveOverlay.setNeedsDisplay()

        case .pen, .highlighter:
            if !activePoints.isEmpty || activeShape != nil {
                // Optional Scribble-to-Erase gesture detection!
                if toolState.scribbleToErase && activeShape == nil && detectScribbleErase(points: activePoints) {
                    let scribbleBox = boundingBox(of: activePoints)
                    let beforeCount = page.strokes.count
                    page.strokes.removeAll { s in
                        s.layerID == currentTargetLayerID() && s.boundingBox.intersects(scribbleBox.insetBy(dx: 8, dy: 8))
                    }
                    if page.strokes.count < beforeCount {
                        VellumTheme.softImpact()
                        commitChange("Scribble Erase")
                        activePoints = []; smoothedPoint = nil
                        liveOverlay.setNeedsDisplay()
                        return
                    }
                }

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
            activePoints = []; activeShape = nil; smoothedPoint = nil
            liveOverlay.setNeedsDisplay()

        default:
            break
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        shapeHoldTimer?.invalidate()
        activeTouch = nil
        activePoints = []; predictedPoints = []; activeShape = nil; activeTapeRect = nil; lassoPath = []
        liveOverlay.setNeedsDisplay()
    }

    // MARK: - Scribble-to-Erase Detector

    private func detectScribbleErase(points: [StrokePoint]) -> Bool {
        guard points.count >= 18 else { return false }
        var reversalsX = 0
        var lastSignX = 0
        for i in 2..<points.count {
            let dx = points[i].x - points[i - 2].x
            if abs(dx) < 3.5 { continue }
            let sign = dx > 0 ? 1 : -1
            if lastSignX != 0 && sign != lastSignX {
                reversalsX += 1
            }
            lastSignX = sign
        }
        let box = boundingBox(of: points)
        let aspect = box.width / max(1, box.height)
        return reversalsX >= 5 && box.width > 24 && box.height < 120 && aspect > 0.7
    }

    private func boundingBox(of pts: [StrokePoint]) -> CGRect {
        guard let f = pts.first else { return .zero }
        var minX = f.x, maxX = f.x, minY = f.y, maxY = f.y
        for p in pts {
            if p.x < minX { minX = p.x }; if p.x > maxX { maxX = p.x }
            if p.y < minY { minY = p.y }; if p.y > maxY { maxY = p.y }
        }
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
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
                self.liveOverlay.setNeedsDisplay()
            }
        }
    }

    // MARK: - Eraser Engine

    private func erase(at point: CGPoint) {
        let radius = max(8, toolState.eraserWidth * 0.65)
        var didModify = false

        if let tapeIdx = page.tapes.firstIndex(where: { $0.rect.insetBy(dx: -6, dy: -6).contains(point) }) {
            page.tapes.remove(at: tapeIdx)
            eraserModified = true
            rebuildCache()
            setNeedsDisplay()
            return
        }

        var updatedStrokes: [InkStroke] = []
        let targetLayer = toolState.activeLayerID

        for stroke in page.strokes {
            if let t = targetLayer, stroke.layerID != t { updatedStrokes.append(stroke); continue }
            if toolState.eraserMode == .highlighterOnly && !stroke.brush.isHighlighter { updatedStrokes.append(stroke); continue }
            guard stroke.boundingBox.insetBy(dx: -radius, dy: -radius).contains(point) else { updatedStrokes.append(stroke); continue }

            if let shape = stroke.shape {
                if shape.rect.insetBy(dx: -radius, dy: -radius).contains(point) { didModify = true; continue }
                updatedStrokes.append(stroke); continue
            }

            if toolState.eraserMode == .stroke || toolState.eraserMode == .highlighterOnly {
                if stroke.points.contains(where: { hypot($0.x - point.x, $0.y - point.y) <= radius + stroke.width * 0.5 }) {
                    didModify = true; continue
                }
                updatedStrokes.append(stroke)
            } else {
                var seg: [StrokePoint] = []
                var split = false
                for p in stroke.points {
                    if hypot(p.x - point.x, p.y - point.y) <= radius {
                        split = true
                        if seg.count >= 2 {
                            var s = stroke; s.id = UUID(); s.points = seg; updatedStrokes.append(s)
                        }
                        seg = []
                    } else {
                        seg.append(p)
                    }
                }
                if split {
                    didModify = true
                    if seg.count >= 2 {
                        var s = stroke; s.id = UUID(); s.points = seg; updatedStrokes.append(s)
                    }
                } else {
                    updatedStrokes.append(stroke)
                }
            }
        }

        if didModify {
            eraserModified = true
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
                inside = pointInPolygon(CGPoint(x: shape.rect.midX, y: shape.rect.midY), polygon: polygon)
            } else {
                let hits = stroke.points.filter { pointInPolygon($0.cgPoint, polygon: polygon) }
                inside = !stroke.points.isEmpty && (Double(hits.count) / Double(stroke.points.count)) > 0.30
            }
            if inside { ids.insert(stroke.id) }
        }
        selectedStrokeIDs = ids
        if !ids.isEmpty, let box = selectionBoundingBox() {
            onLassoActionReady?(page.strokes.filter { ids.contains($0.id) }, box)
        }
    }

    private func selectionBoundingBox() -> CGRect? {
        let selected = page.strokes.filter { selectedStrokeIDs.contains($0.id) }
        guard let first = selected.first else { return nil }
        return selected.dropFirst().reduce(first.boundingBox) { $0.union($1.boundingBox) }
    }

    private func pointInPolygon(_ pt: CGPoint, polygon: [CGPoint]) -> Bool {
        var inside = false
        var j = polygon.count - 1
        for i in 0..<polygon.count {
            let pi = polygon[i], pj = polygon[j]
            if ((pi.y > pt.y) != (pj.y > pt.y)) &&
               (pt.x < (pj.x - pi.x) * (pt.y - pi.y) / max(0.0001, pj.y - pi.y) + pi.x) {
                inside.toggle()
            }
            j = i
        }
        return inside
    }

    // MARK: - Audio Seek & Laser

    private func handleAudioSeekTap(at point: CGPoint) {
        if let stroke = page.strokes.last(where: { $0.audioRecordingID != nil && $0.audioTimestamp != nil && $0.boundingBox.insetBy(dx: -16, dy: -16).contains(point) }),
           let recID = stroke.audioRecordingID, let ts = stroke.audioTimestamp {
            VellumTheme.selectionHaptic()
            onSeekAudio?(recID, ts)
        }
    }

    private func startLaserTimer() {
        laserTimer?.invalidate()
        laserTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            let now = CACurrentMediaTime()
            self.laserPoints.removeAll { now - $0.1 > 1.1 }
            if self.laserPoints.isEmpty {
                self.laserTimer?.invalidate(); self.laserTimer = nil
            }
            self.liveOverlay.setNeedsDisplay()
        }
    }

    // MARK: - Point Telemetry (Real Apple Pencil + Velocity-Simulated Generic Stylus!)

    private func makePoint(from touch: UITouch, overriddenLocation: CGPoint, prevPoint: CGPoint?, prevTime: TimeInterval) -> StrokePoint {
        var isSimulated = false
        let force: CGFloat
        if touch.type == .pencil && touch.maximumPossibleForce > 0 {
            force = max(0.08, min(1.0, touch.force / touch.maximumPossibleForce))
        } else if toolState.simulateVelocityPressure, let prev = prevPoint {
            // Smooth velocity-driven simulated pressure so ANY generic stylus writes like a fountain pen!
            isSimulated = true
            let dt = max(0.004, touch.timestamp - prevTime)
            let speed = hypot(overriddenLocation.x - prev.x, overriddenLocation.y - prev.y) / CGFloat(dt)
            // Slow deliberate strokes → richer heavier ink; fast sweeps → crisp tapered ink
            force = max(0.24, min(0.92, 0.92 - (speed / 2200.0) * 0.65))
        } else {
            force = 0.56
        }

        var roll: CGFloat = 0
        if #available(iOS 17.5, *), touch.type == .pencil {
            roll = touch.rollAngle
        }
        return StrokePoint(
            x: overriddenLocation.x,
            y: overriddenLocation.y,
            force: force,
            altitude: touch.type == .pencil ? touch.altitudeAngle : .pi / 3,
            azimuth: touch.type == .pencil ? touch.azimuthAngle(in: self) : 0,
            roll: roll,
            timestamp: touch.timestamp - strokeStartTime,
            isSimulatedForce: isSimulated
        )
    }

    private func currentTargetLayerID() -> UUID {
        if let active = toolState.activeLayerID, page.layers.contains(where: { $0.id == active }) { return active }
        return page.layers.first?.id ?? UUID()
    }

    private func isCurrentLayerLocked() -> Bool {
        page.layers.first(where: { $0.id == currentTargetLayerID() })?.isLocked ?? false
    }

    private func effectiveBrush() -> BrushType { toolState.tool == .highlighter ? .highlighter : toolState.brush }
    private func effectiveWidth() -> CGFloat { toolState.tool == .highlighter ? max(12, toolState.width) : toolState.width }
    private func effectiveOpacity() -> CGFloat { toolState.tool == .highlighter ? min(0.55, toolState.opacity) : toolState.opacity }

    private func commitChange(_ actionName: String) {
        page.revision += 1
        page.modifiedAt = Date()
        rebuildCache()
        setNeedsDisplay()
        onCommitChange?(page, actionName)
    }
}

extension VellumInkUIView: UIPencilInteractionDelegate {
    func pencilInteractionDidTap(_ interaction: UIPencilInteraction) {
        onPencilDoubleTap?()
    }

    @available(iOS 17.5, *)
    func pencilInteraction(_ interaction: UIPencilInteraction, didReceiveSqueeze squeeze: UIPencilInteraction.Squeeze) {
        if squeeze.phase == .ended { onPencilSqueeze?() }
    }
}
