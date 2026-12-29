import Foundation
import CoreGraphics

// MARK: - Organization Models

struct Folder: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var parentID: UUID? = nil
    var iconName: String = "folder.fill"
    var colorHex: String = "#2B50EC"
    var createdAt: Date = Date()
    var sortOrder: Int = 0
}

struct TagItem: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var colorHex: String = "#C88A2E"
}

// MARK: - Paper Templates & Covers

enum PaperTemplate: String, CaseIterable, Codable, Identifiable {
    case blank
    case ruledNarrow
    case ruledCollege
    case ruledWide
    case gridSmall
    case gridMedium
    case gridEngineering
    case dotted
    case isometric
    case cornell
    case twoColumn
    case threeColumn
    case dailyPlanner
    case weeklyPlanner
    case habitTracker
    case meetingMinutes
    case checklist
    case storyboard
    case musicStaff
    case guitarTab
    case flashcardGrid
    case kanban

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .blank: return "Blank"
        case .ruledNarrow: return "Narrow Ruled"
        case .ruledCollege: return "College Ruled"
        case .ruledWide: return "Wide Ruled"
        case .gridSmall: return "Fine Grid (4mm)"
        case .gridMedium: return "Graph Grid (6mm)"
        case .gridEngineering: return "Engineering"
        case .dotted: return "Dot Grid"
        case .isometric: return "Isometric"
        case .cornell: return "Cornell Notes"
        case .twoColumn: return "Two Columns"
        case .threeColumn: return "Three Columns"
        case .dailyPlanner: return "Daily Schedule"
        case .weeklyPlanner: return "Weekly Planner"
        case .habitTracker: return "Habit Tracker"
        case .meetingMinutes: return "Meeting Notes"
        case .checklist: return "Checklist"
        case .storyboard: return "Storyboard"
        case .musicStaff: return "Music Staff"
        case .guitarTab: return "Guitar Tab"
        case .flashcardGrid: return "Flashcard Grid"
        case .kanban: return "Kanban Board"
        }
    }

    var category: String {
        switch self {
        case .blank, .ruledNarrow, .ruledCollege, .ruledWide: return "Classic"
        case .gridSmall, .gridMedium, .gridEngineering, .dotted, .isometric: return "Technical"
        case .cornell, .twoColumn, .threeColumn, .flashcardGrid, .meetingMinutes: return "Study & Work"
        case .dailyPlanner, .weeklyPlanner, .habitTracker, .checklist, .kanban: return "Planners"
        case .storyboard, .musicStaff, .guitarTab: return "Creative"
        }
    }

    var systemIcon: String {
        switch self {
        case .blank: return "rectangle"
        case .ruledNarrow, .ruledCollege, .ruledWide: return "line.3.horizontal"
        case .gridSmall, .gridMedium, .gridEngineering: return "grid"
        case .dotted: return "circle.grid.3x3.fill"
        case .isometric: return "cube"
        case .cornell: return "sidebar.left"
        case .twoColumn: return "rectangle.split.2x1"
        case .threeColumn: return "rectangle.split.3x1"
        case .dailyPlanner: return "clock"
        case .weeklyPlanner: return "calendar"
        case .habitTracker: return "checkmark.square"
        case .meetingMinutes: return "person.2"
        case .checklist: return "checklist"
        case .storyboard: return "rectangle.grid.2x2"
        case .musicStaff: return "music.note"
        case .guitarTab: return "guitars"
        case .flashcardGrid: return "rectangle.on.rectangle"
        case .kanban: return "chart.bar.doc.horizontal"
        }
    }
}

enum PaperTone: String, CaseIterable, Codable, Identifiable {
    case pureWhite
    case warmAlabaster
    case archivalCream
    case sageTint
    case sepia
    case blueprint
    case charcoal
    case midnight

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .pureWhite: return "Bright"
        case .warmAlabaster: return "Alabaster"
        case .archivalCream: return "Vellum"
        case .sageTint: return "Sage"
        case .sepia: return "Sepia"
        case .blueprint: return "Blueprint"
        case .charcoal: return "Charcoal"
        case .midnight: return "Midnight"
        }
    }

    var backgroundHex: String {
        switch self {
        case .pureWhite: return "#FFFFFF"
        case .warmAlabaster: return "#FAF8F4"
        case .archivalCream: return "#F5EEDB"
        case .sageTint: return "#EFF4F0"
        case .sepia: return "#EDE0C8"
        case .blueprint: return "#16335B"
        case .charcoal: return "#1E2128"
        case .midnight: return "#101218"
        }
    }

    var lineHex: String {
        switch self {
        case .pureWhite: return "#CBD5E1"
        case .warmAlabaster: return "#D4CEC2"
        case .archivalCream: return "#CFC3A9"
        case .sageTint: return "#B9CEC0"
        case .sepia: return "#C4B190"
        case .blueprint: return "#4C7BB5"
        case .charcoal: return "#373D4A"
        case .midnight: return "#282D3B"
        }
    }

    var isDark: Bool {
        switch self {
        case .blueprint, .charcoal, .midnight: return true
        default: return false
        }
    }

    var defaultInkHex: String {
        isDark ? "#F2EFE9" : "#1A1A1F"
    }
}

enum CoverStyle: String, CaseIterable, Codable, Identifiable {
    case midnightIndigo
    case leatherEspresso
    case sageLinen
    case terracotta
    case brassParchment
    case slateMinimal
    case deepForest
    case royalPlum
    case dustyRose
    case oceanBlueprint
    case obsidianGold
    case kraftPaper
    case glacierMist
    case auroraDusk

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .midnightIndigo: return "Midnight"
        case .leatherEspresso: return "Espresso"
        case .sageLinen: return "Sage Linen"
        case .terracotta: return "Terracotta"
        case .brassParchment: return "Parchment"
        case .slateMinimal: return "Slate"
        case .deepForest: return "Forest"
        case .royalPlum: return "Amethyst"
        case .dustyRose: return "Rose"
        case .oceanBlueprint: return "Blueprint"
        case .obsidianGold: return "Obsidian"
        case .kraftPaper: return "Kraft"
        case .glacierMist: return "Glacier"
        case .auroraDusk: return "Aurora"
        }
    }

    var primaryHex: String {
        switch self {
        case .midnightIndigo: return "#1B264F"
        case .leatherEspresso: return "#3E2A22"
        case .sageLinen: return "#527060"
        case .terracotta: return "#9E4F3E"
        case .brassParchment: return "#E8DEC8"
        case .slateMinimal: return "#334155"
        case .deepForest: return "#1B3B32"
        case .royalPlum: return "#442C5E"
        case .dustyRose: return "#9A6271"
        case .oceanBlueprint: return "#164E63"
        case .obsidianGold: return "#14161C"
        case .kraftPaper: return "#B58E63"
        case .glacierMist: return "#DCE5ED"
        case .auroraDusk: return "#2C2E66"
        }
    }

    var accentHex: String {
        switch self {
        case .midnightIndigo: return "#E5AD54"
        case .leatherEspresso: return "#D4A373"
        case .sageLinen: return "#E9EFEA"
        case .terracotta: return "#F3D5C1"
        case .brassParchment: return "#2B50EC"
        case .slateMinimal: return "#CBD5E1"
        case .deepForest: return "#C8D5B9"
        case .royalPlum: return "#E2D4F0"
        case .dustyRose: return "#F8E5EA"
        case .oceanBlueprint: return "#A5F3FC"
        case .obsidianGold: return "#E5AD54"
        case .kraftPaper: return "#3E2A1A"
        case .glacierMist: return "#1E3A5F"
        case .auroraDusk: return "#8B9EFF"
        }
    }

    var isLightCover: Bool {
        switch self {
        case .brassParchment, .glacierMist: return true
        default: return false
        }
    }
}

enum PageOrientation: String, CaseIterable, Codable, Identifiable {
    case portrait
    case landscape
    case square

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .portrait: return "Portrait"
        case .landscape: return "Landscape"
        case .square: return "Square"
        }
    }

    var logicalSize: CGSize {
        switch self {
        case .portrait: return CGSize(width: 820, height: 1060)
        case .landscape: return CGSize(width: 1060, height: 820)
        case .square: return CGSize(width: 960, height: 960)
        }
    }
}

// MARK: - Brushes & Tools

enum BrushType: String, CaseIterable, Codable, Identifiable {
    case fountain
    case ballpoint
    case fineliner
    case gel
    case pencil
    case brush
    case calligraphy
    case highlighter
    case neon
    case dashed

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .fountain: return "Fountain"
        case .ballpoint: return "Ballpoint"
        case .fineliner: return "Fine Liner"
        case .gel: return "Gel Pen"
        case .pencil: return "Graphite"
        case .brush: return "Brush"
        case .calligraphy: return "Calligraphy"
        case .highlighter: return "Highlighter"
        case .neon: return "Neon Glow"
        case .dashed: return "Dashed"
        }
    }

    var systemIcon: String {
        switch self {
        case .fountain: return "pencil.tip"
        case .ballpoint: return "pencil"
        case .fineliner: return "scribble"
        case .gel: return "highlighter"
        case .pencil: return "pencil.and.outline"
        case .brush: return "paintbrush.pointed.fill"
        case .calligraphy: return "signature"
        case .highlighter: return "highlighter"
        case .neon: return "sparkles"
        case .dashed: return "line.diagonal"
        }
    }

    var defaultWidth: CGFloat {
        switch self {
        case .fountain: return 3.2
        case .ballpoint: return 2.2
        case .fineliner: return 1.6
        case .gel: return 2.8
        case .pencil: return 3.5
        case .brush: return 6.0
        case .calligraphy: return 5.5
        case .highlighter: return 20.0
        case .neon: return 5.0
        case .dashed: return 2.4
        }
    }

    var defaultOpacity: CGFloat {
        switch self {
        case .highlighter: return 0.36
        case .pencil: return 0.85
        case .neon: return 0.95
        default: return 1.0
        }
    }

    var isHighlighter: Bool {
        self == .highlighter
    }
}

enum EditorTool: String, CaseIterable, Codable, Identifiable {
    case pen
    case highlighter
    case eraser
    case lasso
    case tape
    case textBox
    case sticker
    case shape
    case laser
    case pan
    case audioSync

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .pen: return "Pen"
        case .highlighter: return "Highlighter"
        case .eraser: return "Eraser"
        case .lasso: return "Lasso"
        case .tape: return "Recall Tape"
        case .textBox: return "Text"
        case .sticker: return "Stickers"
        case .shape: return "Shapes"
        case .laser: return "Laser"
        case .pan: return "Hand / Pan"
        case .audioSync: return "Audio Seek"
        }
    }

    var systemIcon: String {
        switch self {
        case .pen: return "pencil.tip"
        case .highlighter: return "highlighter"
        case .eraser: return "eraser.fill"
        case .lasso: return "lasso"
        case .tape: return "eye.slash.fill"
        case .textBox: return "textbox"
        case .sticker: return "star.square.on.square"
        case .shape: return "square.on.circle"
        case .laser: return "dot.radiowaves.left.and.right"
        case .pan: return "hand.draw"
        case .audioSync: return "waveform.badge.magnifyingglass"
        }
    }
}

enum EraserMode: String, CaseIterable, Codable, Identifiable {
    case stroke
    case partial
    case highlighterOnly

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .stroke: return "Whole Stroke"
        case .partial: return "Precision Partial"
        case .highlighterOnly: return "Highlighter Only"
        }
    }
}

struct PenPreset: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var brush: BrushType
    var colorHex: String
    var width: CGFloat
    var opacity: CGFloat
    var stabilization: Double
}

// MARK: - Ink Geometry & Layers

struct StrokePoint: Codable, Hashable {
    var x: CGFloat
    var y: CGFloat
    var force: CGFloat
    var altitude: CGFloat
    var azimuth: CGFloat
    var roll: CGFloat
    var timestamp: TimeInterval

    init(
        x: CGFloat,
        y: CGFloat,
        force: CGFloat = 0.5,
        altitude: CGFloat = .pi / 3,
        azimuth: CGFloat = 0,
        roll: CGFloat = 0,
        timestamp: TimeInterval = 0
    ) {
        self.x = x
        self.y = y
        self.force = force
        self.altitude = altitude
        self.azimuth = azimuth
        self.roll = roll
        self.timestamp = timestamp
    }

    var cgPoint: CGPoint {
        CGPoint(x: x, y: y)
    }
}

enum ShapeKind: String, CaseIterable, Codable, Identifiable {
    case line
    case arrow
    case doubleArrow
    case rectangle
    case roundedRectangle
    case ellipse
    case triangle
    case diamond
    case star

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .line: return "Line"
        case .arrow: return "Arrow"
        case .doubleArrow: return "Double Arrow"
        case .rectangle: return "Rectangle"
        case .roundedRectangle: return "Rounded Rect"
        case .ellipse: return "Circle / Ellipse"
        case .triangle: return "Triangle"
        case .diamond: return "Diamond"
        case .star: return "Star"
        }
    }

    var systemIcon: String {
        switch self {
        case .line: return "line.diagonal"
        case .arrow: return "arrow.up.right"
        case .doubleArrow: return "arrow.left.and.right"
        case .rectangle: return "rectangle"
        case .roundedRectangle: return "rectangle.roundedtop"
        case .ellipse: return "circle"
        case .triangle: return "triangle"
        case .diamond: return "diamond"
        case .star: return "star"
        }
    }
}

struct RecognizedShape: Codable, Hashable {
    var kind: ShapeKind
    var startX: CGFloat
    var startY: CGFloat
    var endX: CGFloat
    var endY: CGFloat
    var filled: Bool = false

    var rect: CGRect {
        CGRect(
            x: min(startX, endX),
            y: min(startY, endY),
            width: abs(endX - startX),
            height: abs(endY - startY)
        )
    }

    var startPoint: CGPoint { CGPoint(x: startX, y: startY) }
    var endPoint: CGPoint { CGPoint(x: endX, y: endY) }
}

struct InkStroke: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var layerID: UUID
    var brush: BrushType
    var colorHex: String
    var width: CGFloat
    var opacity: CGFloat
    var points: [StrokePoint]
    var shape: RecognizedShape? = nil
    var createdAt: Date = Date()
    var audioRecordingID: UUID? = nil
    var audioTimestamp: TimeInterval? = nil

    var boundingBox: CGRect {
        if let shape {
            return shape.rect.insetBy(dx: -width - 4, dy: -width - 4)
        }
        guard let first = points.first else { return .zero }
        var minX = first.x
        var maxX = first.x
        var minY = first.y
        var maxY = first.y
        for p in points {
            if p.x < minX { minX = p.x }
            if p.x > maxX { maxX = p.x }
            if p.y < minY { minY = p.y }
            if p.y > maxY { maxY = p.y }
        }
        let pad = max(width, 6)
        return CGRect(x: minX - pad, y: minY - pad, width: (maxX - minX) + pad * 2, height: (maxY - minY) + pad * 2)
    }

    func translated(dx: CGFloat, dy: CGFloat) -> InkStroke {
        var copy = self
        copy.points = points.map { p in
            var np = p
            np.x += dx
            np.y += dy
            return np
        }
        if var s = copy.shape {
            s.startX += dx
            s.startY += dy
            s.endX += dx
            s.endY += dy
            copy.shape = s
        }
        return copy
    }

    func scaled(around center: CGPoint, scaleX: CGFloat, scaleY: CGFloat) -> InkStroke {
        var copy = self
        copy.points = points.map { p in
            var np = p
            np.x = center.x + (p.x - center.x) * scaleX
            np.y = center.y + (p.y - center.y) * scaleY
            return np
        }
        if var s = copy.shape {
            s.startX = center.x + (s.startX - center.x) * scaleX
            s.startY = center.y + (s.startY - center.y) * scaleY
            s.endX = center.x + (s.endX - center.x) * scaleX
            s.endY = center.y + (s.endY - center.y) * scaleY
            copy.shape = s
        }
        copy.width = max(0.8, min(60, width * (abs(scaleX) + abs(scaleY)) * 0.5))
        return copy
    }
}

struct InkLayer: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var isVisible: Bool = true
    var isLocked: Bool = false
    var opacity: Double = 1.0
    var order: Int = 0
}

// MARK: - Rich Page Overlays

struct TextBoxItem: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var text: String
    var x: CGFloat
    var y: CGFloat
    var width: CGFloat
    var fontSize: CGFloat = 17
    var colorHex: String = "#1A1A1F"
    var backgroundHex: String? = nil
    var isBold: Bool = false
    var isItalic: Bool = false
    var useSerif: Bool = false
}

struct StickerItem: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var content: String        // Emoji or short stamp text
    var isStamp: Bool = false
    var colorHex: String = "#2B50EC"
    var x: CGFloat
    var y: CGFloat
    var scale: CGFloat = 1.0
    var rotationDegrees: Double = 0
}

struct TapeItem: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var x: CGFloat
    var y: CGFloat
    var width: CGFloat
    var height: CGFloat
    var colorHex: String = "#C88A2E"
    var isRevealed: Bool = false
    var label: String? = nil

    var rect: CGRect {
        CGRect(x: x, y: y, width: width, height: height)
    }
}

struct PageLinkItem: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var label: String
    var targetNotebookID: UUID
    var targetPageID: UUID
    var x: CGFloat
    var y: CGFloat
}

struct CommentPin: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var text: String
    var author: String = "You"
    var x: CGFloat
    var y: CGFloat
    var createdAt: Date = Date()
    var resolved: Bool = false
}

struct EmbeddedImageItem: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var filename: String
    var x: CGFloat
    var y: CGFloat
    var width: CGFloat
    var height: CGFloat
    var rotationDegrees: Double = 0
}

// MARK: - Audio & Transcript

struct TranscriptSegment: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var text: String
    var timestamp: TimeInterval
    var duration: TimeInterval
}

struct AudioRecording: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var title: String
    var filename: String
    var duration: TimeInterval
    var createdAt: Date = Date()
    var transcript: [TranscriptSegment] = []
    var waveformSamples: [Float] = []
}

// MARK: - Pages & Notebooks

struct NotePage: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var index: Int = 0
    var template: PaperTemplate = .cornell
    var paperTone: PaperTone = .warmAlabaster
    var isInfiniteCanvas: Bool = false
    var layers: [InkLayer] = [InkLayer(name: "Layer 1", isVisible: true, isLocked: false, opacity: 1.0, order: 0)]
    var strokes: [InkStroke] = []
    var textBoxes: [TextBoxItem] = []
    var stickers: [StickerItem] = []
    var tapes: [TapeItem] = []
    var links: [PageLinkItem] = []
    var comments: [CommentPin] = []
    var images: [EmbeddedImageItem] = []
    var pdfFilename: String? = nil
    var pdfPageIndex: Int? = nil
    var ocrText: String = ""
    var isBookmarked: Bool = false
    var modifiedAt: Date = Date()
}

struct Notebook: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var title: String
    var subtitle: String = ""
    var folderID: UUID? = nil
    var tagIDs: [UUID] = []
    var coverStyle: CoverStyle = .midnightIndigo
    var defaultTemplate: PaperTemplate = .cornell
    var defaultPaperTone: PaperTone = .warmAlabaster
    var orientation: PageOrientation = .portrait
    var isWhiteboard: Bool = false
    var isFavorite: Bool = false
    var isLocked: Bool = false
    var passcodeHash: String? = nil
    var passcodeSalt: String? = nil
    var sourcePDFName: String? = nil
    var pages: [NotePage] = [NotePage()]
    var recordings: [AudioRecording] = []
    var createdAt: Date = Date()
    var modifiedAt: Date = Date()
    var lastOpenedAt: Date = Date()

    var totalStrokeCount: Int {
        pages.reduce(0) { $0 + $1.strokes.count }
    }

    var combinedSearchableText: String {
        var parts: [String] = [title, subtitle]
        for page in pages {
            parts.append(page.ocrText)
            parts.append(contentsOf: page.textBoxes.map { $0.text })
            parts.append(contentsOf: page.comments.map { $0.text })
            parts.append(contentsOf: page.links.map { $0.label })
        }
        for rec in recordings {
            parts.append(rec.title)
            parts.append(contentsOf: rec.transcript.map { $0.text })
        }
        return parts.joined(separator: " ")
    }
}

// MARK: - Flashcards & Spaced Repetition (SM-2)

struct Flashcard: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var deckID: UUID
    var front: String
    var back: String
    var sourceNotebookID: UUID? = nil
    var sourcePageID: UUID? = nil
    var intervalDays: Double = 0
    var easeFactor: Double = 2.5
    var repetitions: Int = 0
    var nextReviewAt: Date = Date()
    var lastReviewedAt: Date? = nil
    var createdAt: Date = Date()

    var isDue: Bool {
        nextReviewAt <= Date()
    }

    mutating func applyReview(quality: Int) {
        // Classic SM-2 spaced repetition algorithm (quality: 1 Again, 2 Hard, 3 Good, 4 Easy)
        let q = max(1, min(4, quality))
        if q == 1 {
            repetitions = 0
            intervalDays = 0.007 // ~10 minutes
        } else if q == 2 {
            intervalDays = max(0.5, intervalDays == 0 ? 0.5 : intervalDays * 1.2)
            easeFactor = max(1.3, easeFactor - 0.15)
            repetitions += 1
        } else if q == 3 {
            if repetitions == 0 {
                intervalDays = 1
            } else if repetitions == 1 {
                intervalDays = 3
            } else {
                intervalDays = intervalDays * easeFactor
            }
            repetitions += 1
        } else {
            if repetitions == 0 {
                intervalDays = 4
            } else {
                intervalDays = intervalDays * easeFactor * 1.3
            }
            easeFactor = min(3.2, easeFactor + 0.15)
            repetitions += 1
        }
        lastReviewedAt = Date()
        nextReviewAt = Date().addingTimeInterval(intervalDays * 86400)
    }
}

struct FlashcardDeck: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var title: String
    var description: String = ""
    var colorHex: String = "#2B50EC"
    var iconName: String = "rectangle.stack.fill"
    var notebookID: UUID? = nil
    var createdAt: Date = Date()
}

// MARK: - Search Result

struct SearchHit: Identifiable, Hashable {
    var id: UUID = UUID()
    var notebookID: UUID
    var notebookTitle: String
    var pageID: UUID?
    var pageNumber: Int?
    var snippet: String
    var sourceLabel: String
}

// MARK: - Math Result

struct MathEvaluation: Identifiable, Hashable {
    var id: UUID = UUID()
    var expression: String
    var resultText: String
    var steps: [String]
}
