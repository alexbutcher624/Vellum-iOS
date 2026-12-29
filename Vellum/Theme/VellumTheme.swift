import SwiftUI
import UIKit

/// Vellum's editorial design system: warm alabaster & obsidian surfaces paired with
/// archival sapphire-indigo ink and brushed brass highlights.
enum VellumTheme {
    // MARK: - Brand Palette
    static let sapphire = Color(light: UIColor(hex: 0x2B50EC), dark: UIColor(hex: 0x5E81FF))
    static let brass = Color(light: UIColor(hex: 0xC88A2E), dark: UIColor(hex: 0xE5AD54))
    static let sage = Color(light: UIColor(hex: 0x2A8C6A), dark: UIColor(hex: 0x4AC298))
    static let vermilion = Color(light: UIColor(hex: 0xD14B3F), dark: UIColor(hex: 0xF06E62))
    static let plum = Color(light: UIColor(hex: 0x6B4C9A), dark: UIColor(hex: 0x9E7FD1))

    // MARK: - Surfaces
    static let appBackground = Color(light: UIColor(hex: 0xF5F2EB), dark: UIColor(hex: 0x0F1115))
    static let surfacePrimary = Color(light: UIColor(hex: 0xFFFFFF), dark: UIColor(hex: 0x181B21))
    static let surfaceSecondary = Color(light: UIColor(hex: 0xECE8DE), dark: UIColor(hex: 0x21252D))
    static let surfaceElevated = Color(light: UIColor(hex: 0xFDFBF7), dark: UIColor(hex: 0x262B35))
    static let hairline = Color(light: UIColor(hex: 0x1A1A1F, alpha: 0.08), dark: UIColor(hex: 0xFFFFFF, alpha: 0.09))
    static let subtleBorder = Color(light: UIColor(hex: 0x1A1A1F, alpha: 0.12), dark: UIColor(hex: 0xFFFFFF, alpha: 0.14))

    // MARK: - Typography Ink
    static let inkPrimary = Color(light: UIColor(hex: 0x1A1A1F), dark: UIColor(hex: 0xF2EFE9))
    static let inkSecondary = Color(light: UIColor(hex: 0x61606B), dark: UIColor(hex: 0xA0A1AD))
    static let inkTertiary = Color(light: UIColor(hex: 0x8F8E99), dark: UIColor(hex: 0x6D6F7A))

    // MARK: - Ink Palette Swatches (Curated for calm study aesthetics)
    static let inkSwatches: [String] = [
        "#1A1A1F", // Archival Charcoal
        "#2B50EC", // Sapphire Ink
        "#0F5132", // Forest Fountain
        "#9B2C2C", // Oxblood Red
        "#6B4C9A", // Amethyst
        "#C88A2E", // Warm Brass
        "#0B7285", // Deep Teal
        "#D9480F", // Burnt Sienna
        "#FFFFFF", // Chalk White
        "#64748B", // Slate Gray
        "#E11D48", // Crimson Note
        "#2563EB"  // Cobalt
    ]

    static let highlighterSwatches: [String] = [
        "#FDE047", // Lemon Vellum
        "#86EFAC", // Sage Glow
        "#93C5FD", // Sky Wash
        "#FDBA74", // Apricot
        "#F9A8D4", // Rose Quartz
        "#C4B5FD", // Lavender
        "#67E8F9", // Aqua Mist
        "#E2E8F0"  // Soft Gray
    ]

    // MARK: - Fonts
    static func serifTitle(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }

    static func ui(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .default)
    }

    static func mono(_ size: CGFloat, weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }

    // MARK: - Corner Radii
    static let radiusSM: CGFloat = 8
    static let radiusMD: CGFloat = 14
    static let radiusLG: CGFloat = 20
    static let radiusXL: CGFloat = 26

    // MARK: - Haptics
    static func lightImpact() {
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()
    }

    static func softImpact() {
        let generator = UIImpactFeedbackGenerator(style: .soft)
        generator.impactOccurred()
    }

    static func selectionHaptic() {
        let generator = UISelectionFeedbackGenerator()
        generator.selectionChanged()
    }

    static func successHaptic() {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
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
        if cleaned.hasPrefix("#") {
            cleaned.removeFirst()
        }
        var rgbValue: UInt64 = 0x1A1A1F
        Scanner(string: cleaned).scanHexInt64(&rgbValue)
        let r = CGFloat((rgbValue & 0xFF0000) >> 16) / 255.0
        let g = CGFloat((rgbValue & 0x00FF00) >> 8) / 255.0
        let b = CGFloat(rgbValue & 0x0000FF) / 255.0
        self.init(red: r, green: g, blue: b, alpha: alpha)
    }

    var hexString: String {
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: &a)
        let rgb = (Int(round(r * 255)) << 16) | (Int(round(g * 255)) << 8) | Int(round(b * 255))
        return String(format: "#%06X", rgb)
    }

    var isDarkColor: Bool {
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: &a)
        let luminance = 0.299 * r + 0.587 * g + 0.114 * b
        return luminance < 0.5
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

// MARK: - View Modifiers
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
    }
}

struct VellumGlassPillModifier: ViewModifier {
    var cornerRadius: CGFloat = 24

    func body(content: Content) -> some View {
        content
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(VellumTheme.subtleBorder, lineWidth: 0.75)
            )
            .shadow(color: Color.black.opacity(0.12), radius: 18, x: 0, y: 8)
    }
}

extension View {
    func vellumCard(cornerRadius: CGFloat = VellumTheme.radiusMD, fill: Color = VellumTheme.surfacePrimary) -> some View {
        modifier(VellumCardModifier(cornerRadius: cornerRadius, fill: fill))
    }

    func vellumGlassPill(cornerRadius: CGFloat = 24) -> some View {
        modifier(VellumGlassPillModifier(cornerRadius: cornerRadius))
    }
}
