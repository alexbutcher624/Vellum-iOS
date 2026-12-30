import SwiftUI
import UniformTypeIdentifiers

/// Comprehensive Vellum 2.0 Settings including full Generic Stylus / Apple Pencil calibration,
/// palm-rejection radius slider, toolbar dock position, security lock, backup, and optional AI.
struct SettingsView: View {
    @ObservedObject var store: StorageManager
    @ObservedObject var settings: AppSettings

    @State private var backupURL: URL?
    @State private var showBackupImporter = false
    @State private var showPasscodeSetup = false
    @State private var passcodeDraft = ""
    @State private var importMessage = ""

    var body: some View {
        Form {
            Section("Appearance & Workspace") {
                Picker("Theme", selection: $settings.appearance) {
                    ForEach(AppearanceMode.allCases) { mode in Text(mode.displayName).tag(mode) }
                }
                .pickerStyle(.segmented)
                Picker("Toolbar Position", selection: $settings.toolbarDockPosition) {
                    ForEach(ToolbarDockPosition.allCases) { pos in Text(pos.displayName).tag(pos) }
                }
                Picker("Page Scrolling", selection: $settings.scrollDirection) {
                    ForEach(ScrollDirectionMode.allCases) { mode in Text(mode.displayName).tag(mode) }
                }
                Toggle("Show Thumbnail Strip by Default", isOn: $settings.showThumbnailStripDefault)
                Toggle("Metric Ruler (mm)", isOn: $settings.rulerUsesMetric)
            }

            // Dedicated Generic Stylus + Apple Pencil Calibration Section!
            Section {
                Picker("Stylus Mode", selection: $settings.stylusInputMode) {
                    ForEach(StylusInputMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                Text(settings.stylusInputMode.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if settings.stylusInputMode == .genericPalmGuard {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("Palm Rejection Contact Radius")
                            Spacer()
                            Text("\(Int(settings.palmMaxRadius)) pt").font(VellumTheme.mono(12))
                        }
                        Slider(value: $settings.palmMaxRadius, in: 10...36)
                        Text("Tip: Baseus/Goojodoq/ESR nibs are ~5–12 pt; resting palms are typically 22–50 pt. Lower this number if your palm leaves dots.")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }

                Toggle("Velocity-Simulated Pressure (Generic Pens)", isOn: $settings.simulateVelocityPressure)
                Toggle("Scribble-to-Erase Gesture", isOn: $settings.scribbleToErase)
                Toggle("Hold-to-Snap Smart Shapes", isOn: $settings.autoShapeRecognition)

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Default Stroke Stabilization")
                        Spacer()
                        Text("\(Int(settings.defaultStabilization * 100))%").font(VellumTheme.mono(12))
                    }
                    Slider(value: $settings.defaultStabilization, in: 0...0.92)
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Shape Snap Hold Delay")
                        Spacer()
                        Text(String(format: "%.2fs", settings.shapeHoldDuration)).font(VellumTheme.mono(12))
                    }
                    Slider(value: $settings.shapeHoldDuration, in: 0.25...0.85)
                }

                Picker("Apple Pencil Double-Tap", selection: $settings.doubleTapAction) {
                    ForEach(SqueezeAction.allCases) { a in Text(a.displayName).tag(a) }
                }
                Picker("Apple Pencil Pro Squeeze", selection: $settings.squeezeAction) {
                    ForEach(SqueezeAction.allCases) { a in Text(a.displayName).tag(a) }
                }
            } header: {
                Text("Stylus & Generic Pencil Support")
            } footer: {
                Text("Vellum 2.0 supports Apple Pencil, Logitech Crayon, Baseus, Goojodoq, ESR, Adonit, passive disc/rubber styluses, and finger drawing.")
            }

            Section("Customizable Toolbar") {
                ForEach(EditorTool.allCases.filter { $0 != .laser }) { tool in
                    let isEnabled = settings.toolbarTools.contains(tool)
                    Toggle(isOn: Binding(
                        get: { isEnabled },
                        set: { enable in
                            if enable {
                                if !settings.toolbarTools.contains(tool) { settings.toolbarTools.append(tool) }
                            } else if settings.toolbarTools.count > 2 {
                                settings.toolbarTools.removeAll { $0 == tool }
                            }
                        }
                    )) {
                        Label(tool.displayName, systemImage: tool.systemIcon)
                    }
                }
                Button("Reset Default Toolbar") { settings.resetToolbar() }
            }

            Section("Security & Lock") {
                Toggle("App Lock (\(SecurityService.biometricTypeName))", isOn: Binding(
                    get: { settings.appLockEnabled },
                    set: { enabled in
                        if enabled && settings.appPasscodeHash == nil { showPasscodeSetup = true }
                        else { settings.appLockEnabled = enabled }
                    }
                ))
                if settings.appPasscodeHash != nil {
                    Button("Change App Passcode") { showPasscodeSetup = true }
                }
            }

            Section("Local-First Backup & Files") {
                Text("Stored in Files → On My iPhone/iPad → Vellum with zero paid entitlements required.")
                    .font(.caption).foregroundStyle(.secondary)
                if let backupURL {
                    ShareLink(item: backupURL) {
                        Label("Export Full Library Backup (.vellum.json)", systemImage: "externaldrive.badge.plus")
                    }
                }
                Button { showBackupImporter = true } label: {
                    Label("Restore from Backup File", systemImage: "arrow.down.doc")
                }
                if !importMessage.isEmpty {
                    Text(importMessage).font(.caption).foregroundStyle(VellumTheme.sage)
                }
            }

            Section("Study AI (Optional)") {
                Toggle("Local On-Device NLP Only", isOn: $settings.useLocalAIOnly)
                if !settings.useLocalAIOnly {
                    TextField("OpenAI-Compatible Endpoint URL", text: $settings.aiEndpointURL)
                        .autocorrectionDisabled().textInputAutocapitalization(.never)
                    TextField("Model Name", text: $settings.aiModelName).autocorrectionDisabled()
                    SecureField("API Key (Stored on device)", text: $settings.aiAPIKey)
                }
            }

            Section("About Vellum") {
                LabeledContent("Version", value: "2.0.0 (Build 2)")
                LabeledContent("Bundle ID", value: "app.vellum.notes")
                LabeledContent("Target OS", value: "iOS / iPadOS 16.0+")
                LabeledContent("Entitlements", value: "None (Sideload-Safe)")
                LabeledContent("Notebooks", value: "\(store.notebooks.count)")
                LabeledContent("Flashcards", value: "\(store.flashcards.count)")
            }
        }
        .navigationTitle("Settings")
        .onAppear { backupURL = store.exportBackupFile() }
        .fileImporter(isPresented: $showBackupImporter, allowedContentTypes: [.json]) { result in
            if case .success(let url) = result {
                importMessage = store.importBackupFile(from: url) ? "Backup restored!" : "Could not read backup file."
            }
        }
        .alert("Set App Passcode", isPresented: $showPasscodeSetup) {
            SecureField("4+ digit passcode", text: $passcodeDraft)
            Button("Save") {
                if passcodeDraft.count >= 4 {
                    let (hash, salt) = SecurityService.makePasscodeHash(passcode: passcodeDraft)
                    settings.appPasscodeHash = hash; settings.appPasscodeSalt = salt; settings.appLockEnabled = true
                    passcodeDraft = ""; VellumTheme.successHaptic()
                }
            }
            Button("Cancel", role: .cancel) { passcodeDraft = "" }
        }
    }
}
