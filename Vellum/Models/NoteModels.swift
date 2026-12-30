import Foundation
import CoreGraphics

// MARK: - Organization Models

struct Folder: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var parentID: UUID? = nil
    var iconName: String = "folder.fill"
    var colorHex: String = "#2648E5"
    var createdAt: Date = Date()
    var sortOrder: Int = 0
}

struct TagItem: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var colorHex: String = "#B87B22"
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
        case .gridSmall: return "Fine Grid"
        case .gridMedium: return "Graph Grid"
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
        case .warmAlabaster: return "#FCFBF7"
        case .archivalCream: return "#F6EFE0"
        case .sageTint: return "#EEF5F0"
        case .sepia: return "#EDE0C8"
        case .blueprint: return "#15325A"
        case .charcoal: return "#1D2027"
        case .midnight: return "#0F1117"
        }
    }

    var lineHex: String {
        switch self {
        case .pureWhite: return "#CBD5E1"
        case .warmAlabaster: return "#D6CFC1"
        case .archivalCream: return "#CFC3A9"
        case .sageTint: return "#B7CEC0"
        case .sepia: return "#C2AF8C"
        case .blueprint: return "#4C7BB5"
        case .charcoal: return "#373E4D"
        case .midnight: return "#282E3D"
        }
    }

    var isDark: Bool {
        switch self {
        case .blueprint, .charcoal, .midnight: return true
        default: return false
        }
    }

    var defaultInkHex: String {
        isDark ? "#F4F1EC" : "#18181D"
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
        case .sageLinen: return "#4B6959"
        case .terracotta: return "#9E4B3A"
        case .brassParchment: return "#EAE0CB"
        case .slateMinimal: return "#2F3D50"
        case .deepForest: return "#17372E"
        case .royalPlum: return "#41295B"
        case .dustyRose: return "#945968"
        case .oceanBlueprint: return "#124A5F"
        case .obsidianGold: return "#14161D"
        case .kraftPaper: return "#B28A5D"
        case .glacierMist: return "#D9E4EE"
        case .auroraDusk: return "#2A2C63"
        }
    }

    var secondaryHex: String {
        switch self {
        case .midnightIndigo: return "#2E3F80"
        case .leatherEspresso: return "#5A3D31"
        case .sageLinen: return "#6E8E7D"
        case .terracotta: return "#C46B57"
        case .brassParchment: return "#F5EFE0"
        case .slateMinimal: return "#475569"
        case .deepForest: return "#255748"
        case .royalPlum: return "#633E8C"
        case .dustyRose: return "#B87888"
        case .oceanBlueprint: return "#1D6F8A"
        case .obsidianGold: return "#262B38"
        case .kraftPaper: return "#CAA478"
        case .glacierMist: return "#EDF3F8"
        case .auroraDusk: return "#5154A6"
        }
    }

    var accentHex: String {
        switch self {
        case .midnightIndigo: return "#EAB354"
        case .leatherEspresso: return "#DEB285"
        case .sageLinen: return "#EEF3EF"
        case .terracotta: return "#F6DDD0"
        case .brassParchment: return "#2648E5"
        case .slateMinimal: return "#D6DFE9"
        case .deepForest: return "#CBE0C1"
        case .royalPlum: return "#E5D8F5"
        case .dustyRose: return "#FAE7EC"
        case .oceanBlueprint: return "#A5F3FC"
        case .obsidianGold: return "#EAB354"
        case .kraftPaper: return "#3A2618"
        case .glacierMist: return "#1E3A5F"
        case .auroraDusk: return "#A5B4FC"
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

// MARK: - Stylus Compatibility Modes (Works with ALL Generic Pencils!)

enum StylusInputMode: String, CaseIterable, Codable, Identifiable {
    case allStyluses      // Accepts Apple Pencil + ALL generic active/passive styluses + finger
    case genericPalmGuard // Generic stylus mode with smart palm-size rejection & velocity taper
    case applePencilOnly  // Strict Apple Pencil only (finger scrolls/pans)

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .allStyluses: return "All Pencils & Finger"
        case .genericPalmGuard: return "Generic Stylus (Palm Guard)"
        case .applePencilOnly: return "Apple Pencil Only"
        }
    }

    var subtitle: String {
        switch self {
        case .allStyluses: return "Works with every stylus and finger touch"
        case .genericPalmGuard: return "For Baseus, Goojodoq, ESR & passive pens — blocks resting palm automatically"
        case .applePencilOnly: return "1-finger pans & scrolls while Apple Pencil writes"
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
        case .gel: return "drop.fill"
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
        case .fountain: return 3.0
        case .ballpoint: return 2.2
        case .fineliner: return 1.5
        case .gel: return 2.6
        case .pencil: return 3.2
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

    var isHighlighter: Bool { self == .highlighter }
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
        case .pan: return "hand.raised.fill"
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
        case .stroke: return "Stroke"
        case .partial: return "Partial"
        case .highlighterOnly: return "Highlighter"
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
    var isSimulatedForce: Bool = false

    init(
        x: CGFloat,
        y: CGFloat,
        force: CGFloat = 0.5,
        altitude: CGFloat = .pi / 3,
        azimuth: CGFloat = 0,
        roll: CGFloat = 0,
        timestamp: TimeInterval = 0,
        isSimulatedForce: Bool = false
    ) {
        self.x = x
        self.y = y
        self.force = force
        self.altitude = altitude
        self.azimuth = azimuth
        self.roll = roll
        self.timestamp = timestamp
        self.isSimulatedForce = isSimulatedForce
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        x = try c.decode(CGFloat.self, forKey: .x)
        y = try c.decode(CGFloat.self, forKey: .y)
        force = try c.decodeIfPresent(CGFloat.self, forKey: .force) ?? 0.5
        altitude = try c.decodeIfPresent(CGFloat.self, forKey: .altitude) ?? (.pi / 3)
        azimuth = try c.decodeIfPresent(CGFloat.self, forKey: .azimuth) ?? 0
        roll = try c.decodeIfPresent(CGFloat.self, forKey: .roll) ?? 0
        timestamp = try c.decodeIfPresent(TimeInterval.self, forKey: .timestamp) ?? 0
        isSimulatedForce = try c.decodeIfPresent(Bool.self, forKey: .isSimulatedForce) ?? false
    }

    var cgPoint: CGPoint { CGPoint(x: x, y: y) }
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
        CGRect(x: min(startX, endX), y: min(startY, endY), width: abs(endX - startX), height: abs(endY - startY))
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
            return shape.rect.insetBy(dx: -width - 6, dy: -width - 6)
        }
        guard let first = points.first else { return .zero }
        var minX = first.x, maxX = first.x, minY = first.y, maxY = first.y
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
            var np = p; np.x += dx; np.y += dy; return np
        }
        if var s = copy.shape {
            s.startX += dx; s.startY += dy; s.endX += dx; s.endY += dy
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

enum TextFontFamily: String, CaseIterable, Codable, Identifiable {
    case sans
    case serif
    case mono
    case rounded

    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .sans: return "Sans"
        case .serif: return "Serif"
        case .mono: return "Mono"
        case .rounded: return "Soft"
        }
    }
}

enum TextBoxAlignment: String, CaseIterable, Codable {
    case leading, center, trailing
}

struct TextBoxItem: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var text: String
    var x: CGFloat
    var y: CGFloat
    var width: CGFloat
    var fontSize: CGFloat = 17
    var colorHex: String = "#18181D"
    var backgroundHex: String? = nil
    var isBold: Bool = false
    var isItalic: Bool = false
    var isUnderline: Bool = false
    var useSerif: Bool = false
    var fontFamily: TextFontFamily? = nil
    var alignment: TextBoxAlignment? = nil
}

struct StickerItem: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var content: String
    var isStamp: Bool = false
    var colorHex: String = "#2648E5"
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
    var colorHex: String = "#B87B22"
    var isRevealed: Bool = false
    var label: String? = nil

    var rect: CGRect { CGRect(x: x, y: y, width: width, height: height) }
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

struct AudioBookmark: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var label: String
    var timestamp: TimeInterval
}

struct AudioRecording: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var title: String
    var filename: String
    var duration: TimeInterval
    var createdAt: Date = Date()
    var transcript: [TranscriptSegment] = []
    var waveformSamples: [Float] = []
    var bookmarks: [AudioBookmark]? = nil
}

// MARK: - Pages & Notebooks

struct NotePage: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var index: Int = 0
    var revision: Int = 0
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

    init(
        id: UUID = UUID(),
        index: Int = 0,
        revision: Int = 0,
        template: PaperTemplate = .cornell,
        paperTone: PaperTone = .warmAlabaster,
        isInfiniteCanvas: Bool = false,
        layers: [InkLayer] = [InkLayer(name: "Layer 1", isVisible: true, isLocked: false, opacity: 1.0, order: 0)],
        strokes: [InkStroke] = [],
        textBoxes: [TextBoxItem] = [],
        stickers: [StickerItem] = [],
        tapes: [TapeItem] = [],
        links: [PageLinkItem] = [],
        comments: [CommentPin] = [],
        images: [EmbeddedImageItem] = [],
        pdfFilename: String? = nil,
        pdfPageIndex: Int? = nil,
        ocrText: String = "",
        isBookmarked: Bool = false,
        modifiedAt: Date = Date()
    ) {
        self.id = id; self.index = index; self.revision = revision; self.template = template; self.paperTone = paperTone
        self.isInfiniteCanvas = isInfiniteCanvas; self.layers = layers; self.strokes = strokes; self.textBoxes = textBoxes
        self.stickers = stickers; self.tapes = tapes; self.links = links; self.comments = comments; self.images = images
        self.pdfFilename = pdfFilename; self.pdfPageIndex = pdfPageIndex; self.ocrText = ocrText; self.isBookmarked = isBookmarked; self.modifiedAt = modifiedAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        index = try c.decodeIfPresent(Int.self, forKey: .index) ?? 0
        revision = try c.decodeIfPresent(Int.self, forKey: .revision) ?? 0
        template = try c.decodeIfPresent(PaperTemplate.self, forKey: .template) ?? .cornell
        paperTone = try c.decodeIfPresent(PaperTone.self, forKey: .paperTone) ?? .warmAlabaster
        isInfiniteCanvas = try c.decodeIfPresent(Bool.self, forKey: .isInfiniteCanvas) ?? false
        layers = try c.decodeIfPresent([InkLayer].self, forKey: .layers) ?? [InkLayer(name: "Layer 1")]
        strokes = try c.decodeIfPresent([InkStroke].self, forKey: .strokes) ?? []
        textBoxes = try c.decodeIfPresent([TextBoxItem].self, forKey: .textBoxes) ?? []
        stickers = try c.decodeIfPresent([StickerItem].self, forKey: .stickers) ?? []
        tapes = try c.decodeIfPresent([TapeItem].self, forKey: .tapes) ?? []
        links = try c.decodeIfPresent([PageLinkItem].self, forKey: .links) ?? []
        comments = try c.decodeIfPresent([CommentPin].self, forKey: .comments) ?? []
        images = try c.decodeIfPresent([EmbeddedImageItem].self, forKey: .images) ?? []
        pdfFilename = try c.decodeIfPresent(String.self, forKey: .pdfFilename)
        pdfPageIndex = try c.decodeIfPresent(Int.self, forKey: .pdfPageIndex)
        ocrText = try c.decodeIfPresent(String.self, forKey: .ocrText) ?? ""
        isBookmarked = try c.decodeIfPresent(Bool.self, forKey: .isBookmarked) ?? false
        modifiedAt = try c.decodeIfPresent(Date.self, forKey: .modifiedAt) ?? Date()
    }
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
            parts.append(contentsOf: page.textBoxes.map(\.text))
            parts.append(contentsOf: page.comments.map(\.text))
            parts.append(contentsOf: page.links.map(\.label))
        }
        for rec in recordings {
            parts.append(rec.title)
            parts.append(contentsOf: rec.transcript.map(\.text))
            parts.append(contentsOf: (rec.bookmarks ?? []).map(\.label))
        }
        return parts.joined(separator: " ")
    }
}

// MARK: - Flashcards & SM-2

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

    var isDue: Bool { nextReviewAt <= Date() }

    mutating func applyReview(quality: Int) {
        let q = max(1, min(4, quality))
        if q == 1 {
            repetitions = 0; intervalDays = 0.007
        } else if q == 2 {
            intervalDays = max(0.5, intervalDays == 0 ? 0.5 : intervalDays * 1.2)
            easeFactor = max(1.3, easeFactor - 0.15)
            repetitions += 1
        } else if q == 3 {
            intervalDays = repetitions == 0 ? 1 : (repetitions == 1 ? 3 : intervalDays * easeFactor)
            repetitions += 1
        } else {
            intervalDays = repetitions == 0 ? 4 : intervalDays * easeFactor * 1.3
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
    var colorHex: String = "#2648E5"
    var iconName: String = "rectangle.stack.fill"
    var notebookID: UUID? = nil
    var createdAt: Date = Date()
}

struct SearchHit: Identifiable, Hashable {
    var id: UUID = UUID()
    var notebookID: UUID
    var notebookTitle: String
    var pageID: UUID?
    var pageNumber: Int?
    var snippet: String
    var sourceLabel: String
}

struct MathEvaluation: Identifiable, Hashable {
    var id: UUID = UUID()
    var expression: String
    var resultText: String
    var steps: [String]
}
