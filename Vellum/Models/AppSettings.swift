import Foundation
import SwiftUI

enum AppearanceMode: String, CaseIterable, Codable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

enum ScrollDirectionMode: String, CaseIterable, Codable, Identifiable {
    case vertical
    case horizontal

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .vertical: return "Vertical Scroll"
        case .horizontal: return "Horizontal Pages"
        }
    }
}

enum SqueezeAction: String, CaseIterable, Codable, Identifiable {
    case toggleEraser
    case cycleFavorites
    case togglePalette
    case undo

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
    private let key = "vellum.app.settings.v1"

    struct Payload: Codable {
        var appearance: AppearanceMode = .system
        var pencilOnlyMode: Bool = false
        var defaultStabilization: Double = 0.35
        var autoShapeRecognition: Bool = true
        var shapeHoldDuration: Double = 0.42
        var scribbleToErase: Bool = false
        var pressureSensitivity: Double = 1.0
        var scrollDirection: ScrollDirectionMode = .vertical
        var showPageNumbers: Bool = true
        var rulerUsesMetric: Bool = true
        var autoTranscribeAudio: Bool = true
        var showZoomWindowDefault: Bool = false
        var toolbarTools: [EditorTool] = [.pen, .highlighter, .eraser, .lasso, .tape, .textBox, .shape, .sticker, .pan]
        var favoritePens: [PenPreset] = AppSettings.defaultFavoritePens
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
        PenPreset(name: "Sapphire Fountain", brush: .fountain, colorHex: "#2B50EC", width: 3.2, opacity: 1.0, stabilization: 0.40),
        PenPreset(name: "Archival Fine", brush: .fineliner, colorHex: "#1A1A1F", width: 1.8, opacity: 1.0, stabilization: 0.35),
        PenPreset(name: "Brass Highlight", brush: .highlighter, colorHex: "#FDE047", width: 22.0, opacity: 0.35, stabilization: 0.50),
        PenPreset(name: "Oxblood Margin", brush: .gel, colorHex: "#9B2C2C", width: 2.6, opacity: 1.0, stabilization: 0.30),
        PenPreset(name: "Sketch Graphite", brush: .pencil, colorHex: "#334155", width: 3.8, opacity: 0.85, stabilization: 0.25)
    ]

    @Published var appearance: AppearanceMode { didSet { persist() } }
    @Published var pencilOnlyMode: Bool { didSet { persist() } }
    @Published var defaultStabilization: Double { didSet { persist() } }
    @Published var autoShapeRecognition: Bool { didSet { persist() } }
    @Published var shapeHoldDuration: Double { didSet { persist() } }
    @Published var scribbleToErase: Bool { didSet { persist() } }
    @Published var pressureSensitivity: Double { didSet { persist() } }
    @Published var scrollDirection: ScrollDirectionMode { didSet { persist() } }
    @Published var showPageNumbers: Bool { didSet { persist() } }
    @Published var rulerUsesMetric: Bool { didSet { persist() } }
    @Published var autoTranscribeAudio: Bool { didSet { persist() } }
    @Published var showZoomWindowDefault: Bool { didSet { persist() } }
    @Published var toolbarTools: [EditorTool] { didSet { persist() } }
    @Published var favoritePens: [PenPreset] { didSet { persist() } }
    @Published var appLockEnabled: Bool { didSet { persist() } }
    @Published var appPasscodeHash: String? { didSet { persist() } }
    @Published var appPasscodeSalt: String? { didSet { persist() } }
    @Published var squeezeAction: SqueezeAction { didSet { persist() } }
    @Published var doubleTapAction: SqueezeAction = .toggleEraser { didSet { persist() } }
    @Published var aiEndpointURL: String { didSet { persist() } }
    @Published var aiAPIKey: String { didSet { persist() } }
    @Published var aiModelName: String { didSet { persist() } }
    @Published var useLocalAIOnly: Bool { didSet { persist() } }

    private var isLoading = false

    init() {
        let p: Payload
        if let data = UserDefaults.standard.data(forKey: "vellum.app.settings.v1"),
           let decoded = try? JSONDecoder().decode(Payload.self, from: data) {
            p = decoded
        } else {
            p = Payload()
        }
        isLoading = true
        self.appearance = p.appearance
        self.pencilOnlyMode = p.pencilOnlyMode
        self.defaultStabilization = p.defaultStabilization
        self.autoShapeRecognition = p.autoShapeRecognition
        self.shapeHoldDuration = p.shapeHoldDuration
        self.scribbleToErase = p.scribbleToErase
        self.pressureSensitivity = p.pressureSensitivity
        self.scrollDirection = p.scrollDirection
        self.showPageNumbers = p.showPageNumbers
        self.rulerUsesMetric = p.rulerUsesMetric
        self.autoTranscribeAudio = p.autoTranscribeAudio
        self.showZoomWindowDefault = p.showZoomWindowDefault
        self.toolbarTools = p.toolbarTools.isEmpty ? Payload().toolbarTools : p.toolbarTools
        self.favoritePens = p.favoritePens.isEmpty ? Self.defaultFavoritePens : p.favoritePens
        self.appLockEnabled = p.appLockEnabled
        self.appPasscodeHash = p.appPasscodeHash
        self.appPasscodeSalt = p.appPasscodeSalt
        self.squeezeAction = p.squeezeAction
        self.doubleTapAction = p.doubleTapAction
        self.aiEndpointURL = p.aiEndpointURL
        self.aiAPIKey = p.aiAPIKey
        self.aiModelName = p.aiModelName
        self.useLocalAIOnly = p.useLocalAIOnly
        isLoading = false
    }

    private func persist() {
        guard !isLoading else { return }
        let payload = Payload(
            appearance: appearance,
            pencilOnlyMode: pencilOnlyMode,
            defaultStabilization: defaultStabilization,
            autoShapeRecognition: autoShapeRecognition,
            shapeHoldDuration: shapeHoldDuration,
            scribbleToErase: scribbleToErase,
            pressureSensitivity: pressureSensitivity,
            scrollDirection: scrollDirection,
            showPageNumbers: showPageNumbers,
            rulerUsesMetric: rulerUsesMetric,
            autoTranscribeAudio: autoTranscribeAudio,
            showZoomWindowDefault: showZoomWindowDefault,
            toolbarTools: toolbarTools,
            favoritePens: favoritePens,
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
