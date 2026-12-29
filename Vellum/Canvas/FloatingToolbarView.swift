import SwiftUI
import UIKit

/// Sleek, translucent floating toolbar with customizable tools, favorite pen slots,
/// continuous stroke stabilization slider, brush gallery, and compact iPhone layout.
struct FloatingToolbarView: View {
    @Binding var toolState: CanvasToolState
    @Binding var showRuler: Bool
    @Binding var showZoomWindow: Bool
    @ObservedObject var settings: AppSettings
    var canUndo: Bool
    var canRedo: Bool
    var isCompact: Bool
    var onUndo: () -> Void
    var onRedo: () -> Void
    var onOpenStickers: () -> Void

    @State private var showToolPopover = false
    @State private var showCustomColor = false
    @State private var customColor: Color = VellumTheme.sapphire

    var body: some View {
        HStack(spacing: isCompact ? 6 : 10) {
            // Undo / Redo cluster (tucked cleanly off the paper)
            HStack(spacing: 4) {
                Button(action: onUndo) {
                    Image(systemName: "arrow.uturn.backward")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(canUndo ? VellumTheme.inkPrimary : VellumTheme.inkTertiary)
                        .frame(width: 30, height: 30)
                }
                .disabled(!canUndo)

                Button(action: onRedo) {
                    Image(systemName: "arrow.uturn.forward")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(canRedo ? VellumTheme.inkPrimary : VellumTheme.inkTertiary)
                        .frame(width: 30, height: 30)
                }
                .disabled(!canRedo)
            }
            .padding(.horizontal, 4)

            Divider().frame(height: 22)

            // Customizable Tools Row
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: isCompact ? 4 : 6) {
                    ForEach(settings.toolbarTools) { tool in
                        toolButton(for: tool)
                    }

                    // Drafting Ruler Toggle
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                            showRuler.toggle()
                        }
                        VellumTheme.selectionHaptic()
                    } label: {
                        Image(systemName: "ruler")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(showRuler ? .white : VellumTheme.inkPrimary)
                            .frame(width: 34, height: 34)
                            .background(showRuler ? VellumTheme.brass : Color.clear, in: Circle())
                    }
                    .help("Drafting Ruler")

                    // Zoom Window Toggle
                    if !isCompact {
                        Button {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                showZoomWindow.toggle()
                            }
                            VellumTheme.selectionHaptic()
                        } label: {
                            Image(systemName: "plus.magnifyingglass")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(showZoomWindow ? .white : VellumTheme.inkPrimary)
                                .frame(width: 34, height: 34)
                                .background(showZoomWindow ? VellumTheme.sage : Color.clear, in: Circle())
                        }
                        .help("Zoom Writing Window")
                    }
                }
            }

            if !isCompact {
                Divider().frame(height: 22)

                // Quick Ink Swatches
                HStack(spacing: 5) {
                    let swatches = toolState.tool == .highlighter
                        ? Array(VellumTheme.highlighterSwatches.prefix(4))
                        : Array(VellumTheme.inkSwatches.prefix(4))
                    ForEach(swatches, id: \.self) { hex in
                        Button {
                            toolState.colorHex = hex
                            VellumTheme.selectionHaptic()
                        } label: {
                            Circle()
                                .fill(Color(hexString: hex))
                                .frame(width: 22, height: 22)
                                .overlay(
                                    Circle()
                                        .strokeBorder(
                                            toolState.colorHex.uppercased() == hex.uppercased()
                                                ? VellumTheme.sapphire
                                                : Color.black.opacity(0.18),
                                            lineWidth: toolState.colorHex.uppercased() == hex.uppercased() ? 2.5 : 1
                                        )
                                )
                        }
                    }

                    // Active Color / Brush Settings Popover Trigger
                    Button {
                        showToolPopover.toggle()
                    } label: {
                        ZStack {
                            Circle()
                                .fill(Color(hexString: toolState.colorHex))
                                .frame(width: 26, height: 26)
                            Image(systemName: "slider.horizontal.3")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(UIColor(hexString: toolState.colorHex).isDarkColor ? .white : .black)
                        }
                    }
                }
            } else {
                // Compact inspector button for iPhone
                Button {
                    showToolPopover.toggle()
                } label: {
                    Circle()
                        .fill(Color(hexString: toolState.colorHex))
                        .frame(width: 24, height: 24)
                        .overlay(Circle().strokeBorder(VellumTheme.subtleBorder, lineWidth: 1.5))
                }
            }
        }
        .padding(.horizontal, isCompact ? 10 : 14)
        .padding(.vertical, 8)
        .vellumGlassPill(cornerRadius: 24)
        .popover(isPresented: $showToolPopover, arrowEdge: .top) {
            ToolInspectorPopover(
                toolState: $toolState,
                settings: settings,
                customColor: $customColor
            )
            .frame(width: 300)
        }
    }

    @ViewBuilder
    private func toolButton(for tool: EditorTool) -> some View {
        let isSelected = toolState.tool == tool
        Button {
            if tool == .sticker {
                onOpenStickers()
                return
            }
            if isSelected && (tool == .pen || tool == .highlighter || tool == .eraser || tool == .shape || tool == .tape) {
                showToolPopover.toggle()
            } else {
                withAnimation(.easeOut(duration: 0.16)) {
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
                        toolState.width = 3.2
                        toolState.opacity = 1.0
                        toolState.colorHex = "#2B50EC"
                    }
                }
            }
            VellumTheme.selectionHaptic()
        } label: {
            Image(systemName: tool.systemIcon)
                .font(.system(size: 15, weight: isSelected ? .semibold : .regular))
                .foregroundStyle(isSelected ? .white : VellumTheme.inkPrimary)
                .frame(width: 34, height: 34)
                .background(
                    Circle()
                        .fill(isSelected ? VellumTheme.sapphire : Color.clear)
                )
        }
        .help(tool.displayName)
    }
}

/// Rich popover for selecting all 10 brushes, favorite presets, thickness, opacity,
/// continuous stabilization slider, eraser mode, shape kind, and full color wheel.
struct ToolInspectorPopover: View {
    @Binding var toolState: CanvasToolState
    @ObservedObject var settings: AppSettings
    @Binding var customColor: Color

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if toolState.tool == .eraser {
                    Text("Eraser Settings")
                        .font(VellumTheme.serifTitle(17))
                    Picker("Mode", selection: $toolState.eraserMode) {
                        ForEach(EraserMode.allCases) { mode in
                            Text(mode.displayName).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)

                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("Eraser Size")
                            Spacer()
                            Text("\(Int(toolState.eraserWidth)) pt").font(VellumTheme.mono(12))
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        Slider(value: $toolState.eraserWidth, in: 8...64)
                    }
                } else if toolState.tool == .shape {
                    Text("Geometric Shape")
                        .font(VellumTheme.serifTitle(17))
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 72))], spacing: 8) {
                        ForEach(ShapeKind.allCases) { kind in
                            Button {
                                toolState.selectedShapeKind = kind
                                VellumTheme.selectionHaptic()
                            } label: {
                                VStack(spacing: 4) {
                                    Image(systemName: kind.systemIcon)
                                        .font(.system(size: 18))
                                    Text(kind.displayName.components(separatedBy: " ").first ?? kind.displayName)
                                        .font(.system(size: 10))
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(
                                    RoundedRectangle(cornerRadius: 10)
                                        .fill(toolState.selectedShapeKind == kind ? VellumTheme.sapphire : VellumTheme.surfaceSecondary)
                                )
                                .foregroundStyle(toolState.selectedShapeKind == kind ? .white : VellumTheme.inkPrimary)
                            }
                        }
                    }
                } else if toolState.tool == .tape {
                    Text("Active Recall Tape")
                        .font(VellumTheme.serifTitle(17))
                    Text("Drag across text or answers to cover them. Tap any tape strip to peek/reveal.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    HStack(spacing: 10) {
                        ForEach(["#C88A2E", "#2B50EC", "#2A8C6A", "#9B2C2C", "#6B4C9A", "#334155"], id: \.self) { hex in
                            Button {
                                toolState.tapeColorHex = hex
                            } label: {
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(Color(hexString: hex))
                                    .frame(width: 34, height: 26)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 6)
                                            .strokeBorder(toolState.tapeColorHex == hex ? Color.primary : Color.clear, lineWidth: 2)
                                    )
                            }
                        }
                    }
                } else {
                    // Favorite Pen Presets
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Favorites")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button {
                                let preset = PenPreset(
                                    name: "\(toolState.brush.displayName)",
                                    brush: toolState.brush,
                                    colorHex: toolState.colorHex,
                                    width: toolState.width,
                                    opacity: toolState.opacity,
                                    stabilization: toolState.stabilization
                                )
                                settings.favoritePens.append(preset)
                                VellumTheme.successHaptic()
                            } label: {
                                Label("Save Current", systemImage: "star.fill")
                                    .font(.caption2.weight(.semibold))
                            }
                        }
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(settings.favoritePens) { preset in
                                    Button {
                                        toolState.brush = preset.brush
                                        toolState.tool = preset.brush.isHighlighter ? .highlighter : .pen
                                        toolState.colorHex = preset.colorHex
                                        toolState.width = preset.width
                                        toolState.opacity = preset.opacity
                                        toolState.stabilization = preset.stabilization
                                        VellumTheme.selectionHaptic()
                                    } label: {
                                        VStack(spacing: 3) {
                                            Circle()
                                                .fill(Color(hexString: preset.colorHex))
                                                .frame(width: 18, height: 18)
                                                .overlay(Circle().strokeBorder(.white.opacity(0.6), lineWidth: 1))
                                            Text(preset.brush.displayName)
                                                .font(.system(size: 9, weight: .medium))
                                                .foregroundStyle(VellumTheme.inkPrimary)
                                        }
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 6)
                                        .background(VellumTheme.surfaceSecondary, in: RoundedRectangle(cornerRadius: 10))
                                    }
                                }
                            }
                        }
                    }

                    // 10 Brush Engines Grid
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Brush Engine")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 80))], spacing: 6) {
                            ForEach(BrushType.allCases) { brush in
                                Button {
                                    toolState.brush = brush
                                    toolState.tool = brush.isHighlighter ? .highlighter : .pen
                                    toolState.width = brush.defaultWidth
                                    toolState.opacity = brush.defaultOpacity
                                    VellumTheme.selectionHaptic()
                                } label: {
                                    HStack(spacing: 4) {
                                        Image(systemName: brush.systemIcon)
                                            .font(.system(size: 11))
                                        Text(brush.displayName)
                                            .font(.system(size: 11, weight: .medium))
                                            .lineLimit(1)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 7)
                                    .padding(.horizontal, 4)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8)
                                            .fill(toolState.brush == brush ? VellumTheme.sapphire : VellumTheme.surfaceSecondary)
                                    )
                                    .foregroundStyle(toolState.brush == brush ? .white : VellumTheme.inkPrimary)
                                }
                            }
                        }
                    }

                    // Thickness, Opacity, Continuous Stabilization
                    VStack(spacing: 10) {
                        sliderRow(
                            title: "Stroke Width",
                            value: $toolState.width,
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

                    // Ink Swatches + Full ColorPicker
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Ink Color")
                            .font(.caption.weight(.semibold))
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
                                        .overlay(
                                            Circle()
                                                .strokeBorder(toolState.colorHex == hex ? VellumTheme.sapphire : Color.black.opacity(0.18), lineWidth: toolState.colorHex == hex ? 3 : 1)
                                        )
                                }
                            }
                        }
                        ColorPicker("Custom Color", selection: $customColor)
                            .font(.caption)
                            .onChange(of: customColor) { newVal in
                                toolState.colorHex = newVal.hexString
                            }
                    }

                    // Quick Toggles
                    Divider()
                    Toggle("Apple Pencil Only (Palm Reject)", isOn: $settings.pencilOnlyMode)
                        .font(.caption)
                    Toggle("Hold-to-Snap Smart Shapes", isOn: $settings.autoShapeRecognition)
                        .font(.caption)
                }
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

    private func sliderRow(title: String, value: Binding<CGFloat>, range: ClosedRange<CGFloat>, display: String) -> some View {
        sliderRow(
            title: title,
            value: Binding(get: { Double(value.wrappedValue) }, set: { value.wrappedValue = CGFloat($0) }),
            range: Double(range.lowerBound)...Double(range.upperBound),
            display: display
        )
    }
}
