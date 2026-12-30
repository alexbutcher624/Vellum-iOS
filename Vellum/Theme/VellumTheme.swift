import SwiftUI
import UIKit

/// Vellum 2.0 editorial studio design system: crisp gallery surfaces, refined ink depth,
/// warm brass accents, and ultra-clean hairline chrome inspired by luxury physical stationery.
enum VellumTheme {
    // MARK: - Brand Palette
    static let sapphire = Color(light: UIColor(hex: 0x2648E5), dark: UIColor(hex: 0x678BFF))
    static let sapphireSoft = Color(light: UIColor(hex: 0x2648E5, alpha: 0.11), dark: UIColor(hex: 0x678BFF, alpha: 0.18))
    static let brass = Color(light: UIColor(hex: 0xB87B22), dark: UIColor(hex: 0xEAB354))
    static let sage = Color(light: UIColor(hex: 0x1F8A62), dark: UIColor(hex: 0x45C997))
    static let vermilion = Color(light: UIColor(hex: 0xD64236), dark: UIColor(hex: 0xF57165))
    static let plum = Color(light: UIColor(hex: 0x6D48A8), dark: UIColor(hex: 0xA984E3))

    // MARK: - Studio Surfaces
    static let appBackground = Color(light: UIColor(hex: 0xF3F0EA), dark: UIColor(hex: 0x0C0E12))
    static let deskSurface = Color(light: UIColor(hex: 0xE6E2D9), dark: UIColor(hex: 0x13161C))
    static let surfacePrimary = Color(light: UIColor(hex: 0xFFFFFF), dark: UIColor(hex: 0x181B22))
    static let surfaceSecondary = Color(light: UIColor(hex: 0xECE8DF), dark: UIColor(hex: 0x222630))
    static let surfaceElevated = Color(light: UIColor(hex: 0xFCFBF8), dark: UIColor(hex: 0x272C37))
    static let chromeBackground = Color(light: UIColor(hex: 0xFAF8F4, alpha: 0.88), dark: UIColor(hex: 0x161920, alpha: 0.88))
    static let hairline = Color(light: UIColor(hex: 0x18181D, alpha: 0.08), dark: UIColor(hex: 0xFFFFFF, alpha: 0.09))
    static let subtleBorder = Color(light: UIColor(hex: 0x18181D, alpha: 0.14), dark: UIColor(hex: 0xFFFFFF, alpha: 0.16))

    // MARK: - Typography Ink
    static let inkPrimary = Color(light: UIColor(hex: 0x18181D), dark: UIColor(hex: 0xF4F1EC))
    static let inkSecondary = Color(light: UIColor(hex: 0x5E5D68), dark: UIColor(hex: 0x9FA2B0))
    static let inkTertiary = Color(light: UIColor(hex: 0x8F8E99), dark: UIColor(hex: 0x676B78))

    // MARK: - Curated Ink & Highlighter Swatches
    static let inkSwatches: [String] = [
        "#18181D", // Archival Ink
        "#2648E5", // Royal Sapphire
        "#1F5E3B", // Hunter Green
        "#A32929", // Oxblood
        "#6D48A8", // Imperial Plum
        "#B87B22", // Brushed Brass
        "#0C6E82", // Deep Peacock
        "#C84E1B", // Terracotta Ink
        "#475569", // Graphite Slate
        "#D91E5B", // Studio Rose
        "#0284C7", // Cerulean
        "#FFFFFF"  // Chalk White
    ]

    static let highlighterSwatches: [String] = [
        "#FDE047", // Lemon Vellum
        "#86EFAC", // Mint Study
        "#93C5FD", // Cornflower
        "#FDBA74", // Soft Peach
        "#F9A8D4", // Blossom
        "#C4B5FD", // Lavender
        "#67E8F9", // Glacier
        "#CBD5E1"  // Neutral Marker
    ]

    static let coverFilterColors: [String] = [
        "#2648E5", "#1F8A62", "#B87B22", "#D64236", "#6D48A8", "#0C6E82", "#475569"
    ]

    // MARK: - Typography Helpers
    static func serifTitle(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }

    static func ui(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .default)
    }

    static func mono(_ size: CGFloat, weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }

    // MARK: - Motion
    static let quickSpring = Animation.spring(response: 0.26, dampingFraction: 0.82)
    static let gentleSpring = Animation.spring(response: 0.36, dampingFraction: 0.84)

    // MARK: - Radii
    static let radiusSM: CGFloat = 9
    static let radiusMD: CGFloat = 14
    static let radiusLG: CGFloat = 20
    static let radiusXL: CGFloat = 26

    // MARK: - Haptics
    static func lightImpact() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func softImpact() {
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
    }

    static func selectionHaptic() {
        UISelectionFeedbackGenerator().selectionChanged()
    }

    static func successHaptic() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}

// MARK: - Color & UIColor Hex Helpers
extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1.0) {
        let r = CGFloat((hex & 0xFF0000) >> 16) / 255.0
        let g = CGFloat((hex & 0x00FF00) >> 8) / 255.0
        let b = CGFloat(hex & 0x0000FF) / 255.0
        self.init(red: r, green: g, blue: b, alpha: alpha)
    }

    convenience init(hexString: String, alpha: CGFloat = 1.0) {
        var cleaned = hexString.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("#") { cleaned.removeFirst() }
        var rgbValue: UInt64 = 0x18181D
        Scanner(string: cleaned).scanHexInt64(&rgbValue)
        let r = CGFloat((rgbValue & 0xFF0000) >> 16) / 255.0
        let g = CGFloat((rgbValue & 0x00FF00) >> 8) / 255.0
        let b = CGFloat(rgbValue & 0x0000FF) / 255.0
        self.init(red: r, green: g, blue: b, alpha: alpha)
    }

    var hexString: String {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: &a)
        let rgb = (Int(round(max(0, min(1, r)) * 255)) << 16)
            | (Int(round(max(0, min(1, g)) * 255)) << 8)
            | Int(round(max(0, min(1, b)) * 255))
        return String(format: "#%06X", rgb)
    }

    var isDarkColor: Bool {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: &a)
        return (0.299 * r + 0.587 * g + 0.114 * b) < 0.5
    }
}

extension Color {
    init(light: UIColor, dark: UIColor) {
        self.init(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        })
    }

    init(hexString: String, opacity: Double = 1.0) {
        self.init(uiColor: UIColor(hexString: hexString, alpha: CGFloat(opacity)))
    }

    var hexString: String {
        UIColor(self).hexString
    }
}

// MARK: - Elevated Modifiers
struct VellumCardModifier: ViewModifier {
    var cornerRadius: CGFloat = VellumTheme.radiusMD
    var fill: Color = VellumTheme.surfacePrimary

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(fill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(VellumTheme.hairline, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.04), radius: 8, x: 0, y: 3)
    }
}

struct VellumGlassPillModifier: ViewModifier {
    var cornerRadius: CGFloat = 22

    func body(content: Content) -> some View {
        content
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(VellumTheme.subtleBorder, lineWidth: 0.75)
            )
            .shadow(color: Color.black.opacity(0.14), radius: 20, x: 0, y: 8)
    }
}

extension View {
    func vellumCard(cornerRadius: CGFloat = VellumTheme.radiusMD, fill: Color = VellumTheme.surfacePrimary) -> some View {
        modifier(VellumCardModifier(cornerRadius: cornerRadius, fill: fill))
    }

    func vellumGlassPill(cornerRadius: CGFloat = 22) -> some View {
        modifier(VellumGlassPillModifier(cornerRadius: cornerRadius))
    }
}
