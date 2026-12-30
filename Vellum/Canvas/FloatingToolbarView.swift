import SwiftUI
import UIKit

/// Vellum 2.0 Two-Tier Pro Studio Toolbar:
/// - Tier 1: Whisper-clean primary tool bar (Undo/Redo + Tools + Ruler + Zoom Window)
/// - Tier 2: Instant contextual quick ribbon (Favorite Pens, S/M/L nib dots, Color wells,
///           Generic/Apple Stylus mode pill, Eraser modes, Shape gallery, Tape controls!)
struct FloatingToolbarView: View {
    @Binding var toolState: CanvasToolState
    @Binding var showRuler: Bool
    @Binding var showZoomWindow: Bool
    @ObservedObject var settings: AppSettings
    var canUndo: Bool
    var canRedo: Bool
    var isCompact: Bool
    var tapeCount: Int
    var anyTapeHidden: Bool
    var onToggleAllTapes: () -> Void
    var onUndo: () -> Void
    var onRedo: () -> Void
    var onOpenStickers: () -> Void

    @State private var showToolPopover = false
    @State private var customColor: Color = VellumTheme.sapphire

    var body: some View {
        VStack(spacing: 6) {
            // TIER 1: Primary Tools Dock
            HStack(spacing: isCompact ? 5 : 8) {
                // Undo / Redo
                HStack(spacing: 2) {
                    iconAction("arrow.uturn.backward", enabled: canUndo, action: onUndo)
                    iconAction("arrow.uturn.forward", enabled: canRedo, action: onRedo)
                }

                Divider().frame(height: 20)

                // Tool Icons
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: isCompact ? 3 : 5) {
                        ForEach(settings.toolbarTools) { tool in
                            toolButton(for: tool)
                        }

                        // Ruler toggle
                        Button {
                            withAnimation(VellumTheme.quickSpring) { showRuler.toggle() }
                            VellumTheme.selectionHaptic()
                        } label: {
                            Image(systemName: "ruler")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(showRuler ? .white : VellumTheme.inkPrimary)
                                .frame(width: 34, height: 34)
                                .background(showRuler ? VellumTheme.brass : Color.clear, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .help("Drafting Ruler")

                        // Zoom Window toggle (now fully functional!)
                        Button {
                            withAnimation(VellumTheme.quickSpring) { showZoomWindow.toggle() }
                            VellumTheme.selectionHaptic()
                        } label: {
                            Image(systemName: "plus.magnifyingglass")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(showZoomWindow ? .white : VellumTheme.inkPrimary)
                                .frame(width: 34, height: 34)
                                .background(showZoomWindow ? VellumTheme.sage : Color.clear, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .help("Zoom Writing Window")
                    }
                }

                Divider().frame(height: 20)

                // Stylus Compatibility Quick Switcher (Apple Pencil / Generic Palm Guard / All)
                Menu {
                    ForEach(StylusInputMode.allCases) { mode in
                        Button {
                            settings.stylusInputMode = mode
                            toolState.stylusInputMode = mode
                            VellumTheme.selectionHaptic()
                        } label: {
                            Label(
                                mode.displayName,
                                systemImage: settings.stylusInputMode == mode ? "checkmark" : stylusIcon(mode)
                            )
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: stylusIcon(settings.stylusInputMode))
                            .font(.system(size: 12, weight: .semibold))
                        if !isCompact {
                            Text(shortStylusLabel(settings.stylusInputMode))
                                .font(.system(size: 11, weight: .semibold))
                        }
                    }
                    .foregroundStyle(VellumTheme.sapphire)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(VellumTheme.sapphireSoft, in: Capsule())
                }
                .help("Stylus & Palm Rejection Mode")
            }
            .padding(.horizontal, isCompact ? 10 : 14)
            .padding(.vertical, 7)
            .vellumGlassPill(cornerRadius: 18)

            // TIER 2: Contextual Quick Ribbon
            if [.pen, .highlighter, .eraser, .shape, .tape].contains(toolState.tool) {
                contextualRibbon
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .popover(isPresented: $showToolPopover, arrowEdge: .top) {
            ToolInspectorPopover(toolState: $toolState, settings: settings, customColor: $customColor)
                .frame(width: 318)
        }
    }

    // MARK: - Tier 2 Contextual Quick Bar

    @ViewBuilder
    private var contextualRibbon: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                switch toolState.tool {
                case .pen, .highlighter:
                    // Active Brush Selector Chip
                    Button {
                        showToolPopover.toggle()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: toolState.brush.systemIcon)
                                .font(.system(size: 11, weight: .semibold))
                            Text(toolState.brush.displayName)
                                .font(.system(size: 11, weight: .semibold))
                            Image(systemName: "chevron.down")
                                .font(.system(size: 9, weight: .bold))
                        }
                        .foregroundStyle(VellumTheme.inkPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(VellumTheme.surfaceSecondary, in: Capsule())
                    }

                    // 3 Tactile Nib Size Dots (Fine / Medium / Bold)
                    HStack(spacing: 6) {
                        let sizes = toolState.tool == .highlighter ? [14.0, 22.0, 32.0] : settings.penThicknessPresets
                        ForEach(sizes, id: \.self) { sz in
                            let selected = abs(Double(toolState.width) - sz) < 0.8
                            let visualD = toolState.tool == .highlighter
                                ? CGFloat(max(10, min(18, sz * 0.55)))
                                : CGFloat(max(5, min(14, sz * 2.2)))
                            Button {
                                toolState.width = CGFloat(sz)
                                VellumTheme.selectionHaptic()
                            } label: {
                                ZStack {
                                    Circle()
                                        .fill(selected ? VellumTheme.sapphireSoft : Color.clear)
                                        .frame(width: 26, height: 26)
                                    Circle()
                                        .fill(Color(hexString: toolState.colorHex))
                                        .frame(width: visualD, height: visualD)
                                }
                            }
                        }
                    }

                    Divider().frame(height: 18)

                    // Quick Color Wells + Color Picker trigger
                    let colors = toolState.tool == .highlighter ? settings.quickHighlighterColors : settings.quickInkColors
                    HStack(spacing: 6) {
                        ForEach(colors, id: \.self) { hex in
                            let isCurrent = toolState.colorHex.uppercased() == hex.uppercased()
                            Button {
                                toolState.colorHex = hex
                                VellumTheme.selectionHaptic()
                            } label: {
                                Circle()
                                    .fill(Color(hexString: hex))
                                    .frame(width: 21, height: 21)
                                    .overlay(
                                        Circle()
                                            .strokeBorder(isCurrent ? VellumTheme.sapphire : Color.black.opacity(0.16), lineWidth: isCurrent ? 2.5 : 0.8)
                                    )
                                    .scaleEffect(isCurrent ? 1.12 : 1.0)
                            }
                        }

                        Button {
                            showToolPopover.toggle()
                        } label: {
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 20))
                                .foregroundStyle(VellumTheme.inkSecondary)
                        }
                    }

                    if !isCompact {
                        Divider().frame(height: 18)
                        // One-tap Favorite Pen Presets
                        ForEach(settings.favoritePens.prefix(4)) { preset in
                            Button {
                                toolState.brush = preset.brush
                                toolState.tool = preset.brush.isHighlighter ? .highlighter : .pen
                                toolState.colorHex = preset.colorHex
                                toolState.width = preset.width
                                toolState.opacity = preset.opacity
                                toolState.stabilization = preset.stabilization
                                VellumTheme.selectionHaptic()
                            } label: {
                                HStack(spacing: 4) {
                                    Circle()
                                        .fill(Color(hexString: preset.colorHex))
                                        .frame(width: 10, height: 10)
                                    Text(preset.name.components(separatedBy: " ").first ?? preset.brush.displayName)
                                        .font(.system(size: 10, weight: .medium))
                                        .foregroundStyle(VellumTheme.inkPrimary)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(VellumTheme.surfacePrimary, in: Capsule())
                                .overlay(Capsule().strokeBorder(VellumTheme.hairline, lineWidth: 1))
                            }
                        }
                    }

                case .eraser:
                    ForEach(EraserMode.allCases) { mode in
                        Button {
                            toolState.eraserMode = mode
                            VellumTheme.selectionHaptic()
                        } label: {
                            Text(mode.displayName)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(toolState.eraserMode == mode ? .white : VellumTheme.inkPrimary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(toolState.eraserMode == mode ? VellumTheme.sapphire : VellumTheme.surfaceSecondary, in: Capsule())
                        }
                    }
                    Divider().frame(height: 18)
                    ForEach([12.0, 22.0, 38.0], id: \.self) { sz in
                        Button {
                            toolState.eraserWidth = CGFloat(sz)
                            VellumTheme.selectionHaptic()
                        } label: {
                            Circle()
                                .strokeBorder(abs(Double(toolState.eraserWidth) - sz) < 2 ? VellumTheme.sapphire : VellumTheme.inkSecondary, lineWidth: 2)
                                .frame(width: CGFloat(10 + sz * 0.3), height: CGFloat(10 + sz * 0.3))
                        }
                    }

                case .shape:
                    ForEach(ShapeKind.allCases) { kind in
                        Button {
                            toolState.selectedShapeKind = kind
                            VellumTheme.selectionHaptic()
                        } label: {
                            Image(systemName: kind.systemIcon)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(toolState.selectedShapeKind == kind ? .white : VellumTheme.inkPrimary)
                                .frame(width: 28, height: 28)
                                .background(toolState.selectedShapeKind == kind ? VellumTheme.sapphire : VellumTheme.surfaceSecondary, in: RoundedRectangle(cornerRadius: 7))
                        }
                    }

                case .tape:
                    Text("Drag over text to mask")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(VellumTheme.inkSecondary)
                    ForEach(["#B87B22", "#2648E5", "#1F8A62", "#A32929", "#6D48A8", "#334155"], id: \.self) { hex in
                        Button {
                            toolState.tapeColorHex = hex
                            VellumTheme.selectionHaptic()
                        } label: {
                            RoundedRectangle(cornerRadius: 5)
                                .fill(Color(hexString: hex))
                                .frame(width: 24, height: 18)
                                .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(toolState.tapeColorHex == hex ? Color.primary : .clear, lineWidth: 2))
                        }
                    }
                    if tapeCount > 0 {
                        Button(action: onToggleAllTapes) {
                            Label(anyTapeHidden ? "Reveal All" : "Hide All", systemImage: anyTapeHidden ? "eye" : "eye.slash")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(VellumTheme.brass)
                        }
                    }

                default:
                    EmptyView()
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
        }
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(VellumTheme.hairline, lineWidth: 0.75))
        .shadow(color: .black.opacity(0.08), radius: 10, y: 4)
        .padding(.horizontal, isCompact ? 6 : 24)
    }

    // MARK: - Buttons

    private func iconAction(_ name: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: name)
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(enabled ? VellumTheme.inkPrimary : VellumTheme.inkTertiary)
                .frame(width: 29, height: 29)
        }
        .disabled(!enabled)
    }

    @ViewBuilder
    private func toolButton(for tool: EditorTool) -> some View {
        let isSelected = toolState.tool == tool
        Button {
            if tool == .sticker {
                onOpenStickers(); return
            }
            if isSelected && [.pen, .highlighter, .eraser, .shape, .tape].contains(tool) {
                showToolPopover.toggle()
            } else {
                withAnimation(VellumTheme.quickSpring) {
                    toolState.tool = tool
                    if tool == .highlighter {
                        toolState.brush = .highlighter
                        toolState.width = max(16, toolState.width)
                        toolState.opacity = 0.36
                        if !VellumTheme.highlighterSwatches.contains(toolState.colorHex) {
                            toolState.colorHex = VellumTheme.highlighterSwatches[0]
                        }
                    } else if tool == .pen && toolState.brush == .highlighter {
                        toolState.brush = .fountain
                        toolState.width = 3.0
                        toolState.opacity = 1.0
                        toolState.colorHex = "#2648E5"
                    }
                }
            }
            VellumTheme.selectionHaptic()
        } label: {
            Image(systemName: tool.systemIcon)
                .font(.system(size: 14.5, weight: isSelected ? .semibold : .regular))
                .foregroundStyle(isSelected ? .white : VellumTheme.inkPrimary)
                .frame(width: 34, height: 34)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(isSelected ? VellumTheme.sapphire : Color.clear)
                )
        }
        .help(tool.displayName)
    }

    private func stylusIcon(_ mode: StylusInputMode) -> String {
        switch mode {
        case .allStyluses: return "hand.draw"
        case .genericPalmGuard: return "pencil.and.scribble"
        case .applePencilOnly: return "applepencil"
        }
    }

    private func shortStylusLabel(_ mode: StylusInputMode) -> String {
        switch mode {
        case .allStyluses: return "All"
        case .genericPalmGuard: return "Generic"
        case .applePencilOnly: return "Pencil"
        }
    }
}

/// Full Brush, Stabilization, Generic Stylus Calibration & Color Wheel Popover.
struct ToolInspectorPopover: View {
    @Binding var toolState: CanvasToolState
    @ObservedObject var settings: AppSettings
    @Binding var customColor: Color

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Stylus Compatibility Header Card
                VStack(alignment: .leading, spacing: 8) {
                    Text("STYLUS & PALM REJECTION")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.secondary)
                    Picker("Input", selection: $settings.stylusInputMode) {
                        Text("All").tag(StylusInputMode.allStyluses)
                        Text("Generic").tag(StylusInputMode.genericPalmGuard)
                        Text("Apple").tag(StylusInputMode.applePencilOnly)
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: settings.stylusInputMode) { m in
                        toolState.stylusInputMode = m
                    }
                    Text(settings.stylusInputMode.subtitle)
                        .font(.caption2)
                        .foregroundStyle(.secondary)

                    if settings.stylusInputMode == .genericPalmGuard {
                        sliderRow(
                            title: "Palm Reject Threshold",
                            value: $settings.palmMaxRadius,
                            range: 10...36,
                            display: "\(Int(settings.palmMaxRadius)) pt"
                        )
                        .onChange(of: settings.palmMaxRadius) { v in toolState.palmMaxRadius = CGFloat(v) }
                    }

                    Toggle("Velocity-Simulated Pressure (Generic Pens)", isOn: $settings.simulateVelocityPressure)
                        .font(.caption)
                        .onChange(of: settings.simulateVelocityPressure) { v in toolState.simulateVelocityPressure = v }
                }
                .padding(12)
                .background(VellumTheme.surfaceSecondary.opacity(0.7), in: RoundedRectangle(cornerRadius: 12))

                // 10 Brushes
                VStack(alignment: .leading, spacing: 8) {
                    Text("BRUSH ENGINE")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.secondary)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 84))], spacing: 6) {
                        ForEach(BrushType.allCases) { brush in
                            Button {
                                toolState.brush = brush
                                toolState.tool = brush.isHighlighter ? .highlighter : .pen
                                toolState.width = brush.defaultWidth
                                toolState.opacity = brush.defaultOpacity
                                VellumTheme.selectionHaptic()
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: brush.systemIcon).font(.system(size: 11))
                                    Text(brush.displayName).font(.system(size: 11, weight: .medium)).lineLimit(1)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(RoundedRectangle(cornerRadius: 9).fill(toolState.brush == brush ? VellumTheme.sapphire : VellumTheme.surfaceSecondary))
                                .foregroundStyle(toolState.brush == brush ? .white : VellumTheme.inkPrimary)
                            }
                        }
                    }
                }

                // Sliders
                VStack(spacing: 10) {
                    sliderRow(
                        title: "Stroke Width",
                        value: Binding(get: { Double(toolState.width) }, set: { toolState.width = CGFloat($0) }),
                        range: toolState.brush.isHighlighter ? 8...48 : 0.8...22,
                        display: String(format: "%.1f pt", toolState.width)
                    )
                    sliderRow(
                        title: "Opacity",
                        value: Binding(get: { Double(toolState.opacity) }, set: { toolState.opacity = CGFloat($0) }),
                        range: 0.12...1.0,
                        display: "\(Int(toolState.opacity * 100))%"
                    )
                    sliderRow(
                        title: "Stabilization",
                        value: $toolState.stabilization,
                        range: 0.0...0.92,
                        display: "\(Int(toolState.stabilization * 100))%"
                    )
                }

                // Colors + Save Preset
                VStack(alignment: .leading, spacing: 8) {
                    Text("INK COLOR")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.secondary)
                    let palette = toolState.tool == .highlighter ? VellumTheme.highlighterSwatches : VellumTheme.inkSwatches
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 32))], spacing: 8) {
                        ForEach(palette, id: \.self) { hex in
                            Button {
                                toolState.colorHex = hex
                                VellumTheme.selectionHaptic()
                            } label: {
                                Circle()
                                    .fill(Color(hexString: hex))
                                    .frame(width: 28, height: 28)
                                    .overlay(Circle().strokeBorder(toolState.colorHex == hex ? VellumTheme.sapphire : Color.black.opacity(0.18), lineWidth: toolState.colorHex == hex ? 3 : 1))
                            }
                        }
                    }
                    ColorPicker("Custom Color", selection: $customColor)
                        .font(.caption)
                        .onChange(of: customColor) { newVal in toolState.colorHex = newVal.hexString }
                }

                Divider()

                Toggle("Hold-to-Snap Smart Shapes", isOn: $settings.autoShapeRecognition)
                    .font(.caption)
                    .onChange(of: settings.autoShapeRecognition) { v in toolState.autoShapeRecognition = v }
                Toggle("Scribble-to-Erase Gesture", isOn: $settings.scribbleToErase)
                    .font(.caption)
                    .onChange(of: settings.scribbleToErase) { v in toolState.scribbleToErase = v }

                Button {
                    let preset = PenPreset(
                        name: toolState.brush.displayName,
                        brush: toolState.brush,
                        colorHex: toolState.colorHex,
                        width: toolState.width,
                        opacity: toolState.opacity,
                        stabilization: toolState.stabilization
                    )
                    settings.favoritePens.append(preset)
                    VellumTheme.successHaptic()
                } label: {
                    Label("Pin to Favorite Pens", systemImage: "star.fill")
                        .font(.caption.weight(.semibold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(16)
        }
        .background(VellumTheme.surfaceElevated)
    }

    private func sliderRow(title: String, value: Binding<Double>, range: ClosedRange<Double>, display: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(title)
                Spacer()
                Text(display).font(VellumTheme.mono(11))
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            Slider(value: value, in: range)
        }
    }
}
