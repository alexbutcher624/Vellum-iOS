import Foundation
import SwiftUI

enum AppearanceMode: String, CaseIterable, Codable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var displayName: String { rawValue.capitalized }
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

enum ScrollDirectionMode: String, CaseIterable, Codable, Identifiable {
    case vertical, horizontal
    var id: String { rawValue }
    var displayName: String { self == .vertical ? "Vertical Continuous" : "Horizontal Pages" }
}

enum ToolbarDockPosition: String, CaseIterable, Codable, Identifiable {
    case top, bottom
    var id: String { rawValue }
    var displayName: String { self == .top ? "Top Dock" : "Bottom Dock" }
}

enum SqueezeAction: String, CaseIterable, Codable, Identifiable {
    case toggleEraser, cycleFavorites, togglePalette, undo
    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .toggleEraser: return "Toggle Pen / Eraser"
        case .cycleFavorites: return "Cycle Favorite Pens"
        case .togglePalette: return "Show Quick Palette"
        case .undo: return "Undo Last Stroke"
        }
    }
}

@MainActor
final class AppSettings: ObservableObject {
    private let defaults = UserDefaults.standard
    private let key = "vellum.app.settings.v2"

    struct Payload: Codable {
        var appearance: AppearanceMode = .system
        var stylusInputMode: StylusInputMode = .allStyluses
        var pencilOnlyMode: Bool = false
        var simulateVelocityPressure: Bool = true
        var palmMaxRadius: Double = 22.0
        var defaultStabilization: Double = 0.30
        var autoShapeRecognition: Bool = true
        var shapeHoldDuration: Double = 0.42
        var scribbleToErase: Bool = true
        var pressureSensitivity: Double = 1.0
        var scrollDirection: ScrollDirectionMode = .vertical
        var toolbarDockPosition: ToolbarDockPosition = .top
        var showPageNumbers: Bool = true
        var rulerUsesMetric: Bool = true
        var autoTranscribeAudio: Bool = true
        var showZoomWindowDefault: Bool = false
        var showThumbnailStripDefault: Bool = false
        var toolbarTools: [EditorTool] = [.pen, .highlighter, .eraser, .lasso, .tape, .textBox, .shape, .sticker, .pan]
        var favoritePens: [PenPreset] = AppSettings.defaultFavoritePens
        var penThicknessPresets: [Double] = [1.5, 3.0, 5.8]
        var quickInkColors: [String] = ["#18181D", "#2648E5", "#A32929", "#1F5E3B", "#6D48A8", "#B87B22"]
        var quickHighlighterColors: [String] = ["#FDE047", "#86EFAC", "#93C5FD", "#FDBA74", "#F9A8D4"]
        var appLockEnabled: Bool = false
        var appPasscodeHash: String? = nil
        var appPasscodeSalt: String? = nil
        var squeezeAction: SqueezeAction = .toggleEraser
        var doubleTapAction: SqueezeAction = .toggleEraser
        var aiEndpointURL: String = ""
        var aiAPIKey: String = ""
        var aiModelName: String = "gpt-4o-mini"
        var useLocalAIOnly: Bool = true
    }

    static let defaultFavoritePens: [PenPreset] = [
        PenPreset(name: "Royal Fountain", brush: .fountain, colorHex: "#2648E5", width: 3.0, opacity: 1.0, stabilization: 0.35),
        PenPreset(name: "Archival Fine", brush: .fineliner, colorHex: "#18181D", width: 1.6, opacity: 1.0, stabilization: 0.30),
        PenPreset(name: "Lemon Marker", brush: .highlighter, colorHex: "#FDE047", width: 22.0, opacity: 0.35, stabilization: 0.48),
        PenPreset(name: "Oxblood Margin", brush: .gel, colorHex: "#A32929", width: 2.5, opacity: 1.0, stabilization: 0.28),
        PenPreset(name: "Graphite Sketch", brush: .pencil, colorHex: "#334155", width: 3.5, opacity: 0.85, stabilization: 0.20),
        PenPreset(name: "Calligraphy", brush: .calligraphy, colorHex: "#1F5E3B", width: 5.2, opacity: 1.0, stabilization: 0.40)
    ]

    @Published var appearance: AppearanceMode { didSet { persist() } }
    @Published var stylusInputMode: StylusInputMode {
        didSet {
            pencilOnlyMode = (stylusInputMode == .applePencilOnly)
            persist()
        }
    }
    @Published var pencilOnlyMode: Bool { didSet { persist() } }
    @Published var simulateVelocityPressure: Bool { didSet { persist() } }
    @Published var palmMaxRadius: Double { didSet { persist() } }
    @Published var defaultStabilization: Double { didSet { persist() } }
    @Published var autoShapeRecognition: Bool { didSet { persist() } }
    @Published var shapeHoldDuration: Double { didSet { persist() } }
    @Published var scribbleToErase: Bool { didSet { persist() } }
    @Published var pressureSensitivity: Double { didSet { persist() } }
    @Published var scrollDirection: ScrollDirectionMode { didSet { persist() } }
    @Published var toolbarDockPosition: ToolbarDockPosition { didSet { persist() } }
    @Published var showPageNumbers: Bool { didSet { persist() } }
    @Published var rulerUsesMetric: Bool { didSet { persist() } }
    @Published var autoTranscribeAudio: Bool { didSet { persist() } }
    @Published var showZoomWindowDefault: Bool { didSet { persist() } }
    @Published var showThumbnailStripDefault: Bool { didSet { persist() } }
    @Published var toolbarTools: [EditorTool] { didSet { persist() } }
    @Published var favoritePens: [PenPreset] { didSet { persist() } }
    @Published var penThicknessPresets: [Double] { didSet { persist() } }
    @Published var quickInkColors: [String] { didSet { persist() } }
    @Published var quickHighlighterColors: [String] { didSet { persist() } }
    @Published var appLockEnabled: Bool { didSet { persist() } }
    @Published var appPasscodeHash: String? { didSet { persist() } }
    @Published var appPasscodeSalt: String? { didSet { persist() } }
    @Published var squeezeAction: SqueezeAction { didSet { persist() } }
    @Published var doubleTapAction: SqueezeAction { didSet { persist() } }
    @Published var aiEndpointURL: String { didSet { persist() } }
    @Published var aiAPIKey: String { didSet { persist() } }
    @Published var aiModelName: String { didSet { persist() } }
    @Published var useLocalAIOnly: Bool { didSet { persist() } }

    private var isLoading = false

    init() {
        let p: Payload
        if let data = UserDefaults.standard.data(forKey: "vellum.app.settings.v2"),
           let decoded = try? JSONDecoder().decode(Payload.self, from: data) {
            p = decoded
        } else {
            p = Payload()
        }
        isLoading = true
        appearance = p.appearance
        stylusInputMode = p.stylusInputMode
        pencilOnlyMode = p.pencilOnlyMode
        simulateVelocityPressure = p.simulateVelocityPressure
        palmMaxRadius = p.palmMaxRadius
        defaultStabilization = p.defaultStabilization
        autoShapeRecognition = p.autoShapeRecognition
        shapeHoldDuration = p.shapeHoldDuration
        scribbleToErase = p.scribbleToErase
        pressureSensitivity = p.pressureSensitivity
        scrollDirection = p.scrollDirection
        toolbarDockPosition = p.toolbarDockPosition
        showPageNumbers = p.showPageNumbers
        rulerUsesMetric = p.rulerUsesMetric
        autoTranscribeAudio = p.autoTranscribeAudio
        showZoomWindowDefault = p.showZoomWindowDefault
        showThumbnailStripDefault = p.showThumbnailStripDefault
        toolbarTools = p.toolbarTools.isEmpty ? Payload().toolbarTools : p.toolbarTools
        favoritePens = p.favoritePens.isEmpty ? Self.defaultFavoritePens : p.favoritePens
        penThicknessPresets = p.penThicknessPresets.count == 3 ? p.penThicknessPresets : [1.5, 3.0, 5.8]
        quickInkColors = p.quickInkColors.isEmpty ? Payload().quickInkColors : p.quickInkColors
        quickHighlighterColors = p.quickHighlighterColors.isEmpty ? Payload().quickHighlighterColors : p.quickHighlighterColors
        appLockEnabled = p.appLockEnabled
        appPasscodeHash = p.appPasscodeHash
        appPasscodeSalt = p.appPasscodeSalt
        squeezeAction = p.squeezeAction
        doubleTapAction = p.doubleTapAction
        aiEndpointURL = p.aiEndpointURL
        aiAPIKey = p.aiAPIKey
        aiModelName = p.aiModelName
        useLocalAIOnly = p.useLocalAIOnly
        isLoading = false
    }

    private func persist() {
        guard !isLoading else { return }
        let payload = Payload(
            appearance: appearance,
            stylusInputMode: stylusInputMode,
            pencilOnlyMode: pencilOnlyMode,
            simulateVelocityPressure: simulateVelocityPressure,
            palmMaxRadius: palmMaxRadius,
            defaultStabilization: defaultStabilization,
            autoShapeRecognition: autoShapeRecognition,
            shapeHoldDuration: shapeHoldDuration,
            scribbleToErase: scribbleToErase,
            pressureSensitivity: pressureSensitivity,
            scrollDirection: scrollDirection,
            toolbarDockPosition: toolbarDockPosition,
            showPageNumbers: showPageNumbers,
            rulerUsesMetric: rulerUsesMetric,
            autoTranscribeAudio: autoTranscribeAudio,
            showZoomWindowDefault: showZoomWindowDefault,
            showThumbnailStripDefault: showThumbnailStripDefault,
            toolbarTools: toolbarTools,
            favoritePens: favoritePens,
            penThicknessPresets: penThicknessPresets,
            quickInkColors: quickInkColors,
            quickHighlighterColors: quickHighlighterColors,
            appLockEnabled: appLockEnabled,
            appPasscodeHash: appPasscodeHash,
            appPasscodeSalt: appPasscodeSalt,
            squeezeAction: squeezeAction,
            doubleTapAction: doubleTapAction,
            aiEndpointURL: aiEndpointURL,
            aiAPIKey: aiAPIKey,
            aiModelName: aiModelName,
            useLocalAIOnly: useLocalAIOnly
        )
        if let data = try? JSONEncoder().encode(payload) {
            defaults.set(data, forKey: key)
        }
    }

    func resetToolbar() {
        toolbarTools = [.pen, .highlighter, .eraser, .lasso, .tape, .textBox, .shape, .sticker, .pan]
    }
}
