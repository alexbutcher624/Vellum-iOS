import SwiftUI
import UniformTypeIdentifiers

/// Comprehensive settings for appearance, Apple Pencil dynamics, toolbar customization,
/// security / app lock, local backup & Files export, optional AI endpoint, and sideloading info.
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
            // Appearance
            Section("Appearance") {
                Picker("Theme", selection: $settings.appearance) {
                    ForEach(AppearanceMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                Picker("Page Scrolling", selection: $settings.scrollDirection) {
                    ForEach(ScrollDirectionMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                Toggle("Show Page Numbers", isOn: $settings.showPageNumbers)
                Toggle("Metric Ruler (mm)", isOn: $settings.rulerUsesMetric)
            }

            // Handwriting & Apple Pencil
            Section("Handwriting & Apple Pencil") {
                Toggle("Apple Pencil Only (Palm Rejection)", isOn: $settings.pencilOnlyMode)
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
                Picker("Pencil Double-Tap", selection: $settings.doubleTapAction) {
                    ForEach(SqueezeAction.allCases) { a in
                        Text(a.displayName).tag(a)
                    }
                }
                Picker("Pencil Pro Squeeze", selection: $settings.squeezeAction) {
                    ForEach(SqueezeAction.allCases) { a in
                        Text(a.displayName).tag(a)
                    }
                }
            }

            // Customizable Toolbar
            Section("Customizable Toolbar") {
                ForEach(EditorTool.allCases.filter { $0 != .laser }) { tool in
                    let isEnabled = settings.toolbarTools.contains(tool)
                    Toggle(isOn: Binding(
                        get: { isEnabled },
                        set: { enable in
                            if enable {
                                if !settings.toolbarTools.contains(tool) {
                                    settings.toolbarTools.append(tool)
                                }
                            } else if settings.toolbarTools.count > 2 {
                                settings.toolbarTools.removeAll { $0 == tool }
                            }
                        }
                    )) {
                        Label(tool.displayName, systemImage: tool.systemIcon)
                    }
                }
                Button("Reset Default Toolbar") {
                    settings.resetToolbar()
                }
            }

            // Security & Privacy
            Section("Security & Lock") {
                Toggle("App Lock (\(SecurityService.biometricTypeName))", isOn: Binding(
                    get: { settings.appLockEnabled },
                    set: { enabled in
                        if enabled && settings.appPasscodeHash == nil {
                            showPasscodeSetup = true
                        } else {
                            settings.appLockEnabled = enabled
                        }
                    }
                ))
                if settings.appPasscodeHash != nil {
                    Button("Change App Passcode") { showPasscodeSetup = true }
                }
            }

            // Local-First Backup & Sync
            Section("Local-First Backup & iCloud Drive") {
                Text("Notes are stored directly in On My iPhone/iPad → Vellum (with zero paid entitlements required for SideStore, AltStore, eSign, or LiveContainer). Move or back up anytime to iCloud Drive via Files.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let backupURL {
                    ShareLink(item: backupURL) {
                        Label("Export Full Library Backup (.vellum.json)", systemImage: "externaldrive.badge.plus")
                    }
                }
                Button {
                    showBackupImporter = true
                } label: {
                    Label("Restore from Backup File", systemImage: "arrow.down.doc")
                }
                if !importMessage.isEmpty {
                    Text(importMessage).font(.caption).foregroundStyle(VellumTheme.sage)
                }
            }

            // Optional AI Provider
            Section("Study AI (Optional)") {
                Toggle("Local On-Device NLP Only", isOn: $settings.useLocalAIOnly)
                if !settings.useLocalAIOnly {
                    TextField("OpenAI-Compatible Endpoint URL", text: $settings.aiEndpointURL)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    TextField("Model Name", text: $settings.aiModelName)
                        .autocorrectionDisabled()
                    SecureField("API Key (Stored on device)", text: $settings.aiAPIKey)
                }
            }

            // About & Sideload Diagnostics
            Section("About Vellum") {
                LabeledContent("Version", value: "1.0.0 (Build 1)")
                LabeledContent("Bundle ID", value: "app.vellum.notes")
                LabeledContent("Target OS", value: "iOS / iPadOS 16.0+")
                LabeledContent("Entitlements", value: "None (Sideload-Safe)")
                LabeledContent("Notebooks", value: "\(store.notebooks.count)")
                LabeledContent("Flashcards", value: "\(store.flashcards.count)")
            }
        }
        .navigationTitle("Settings")
        .onAppear {
            backupURL = store.exportBackupFile()
        }
        .fileImporter(isPresented: $showBackupImporter, allowedContentTypes: [.json]) { result in
            if case .success(let url) = result {
                importMessage = store.importBackupFile(from: url)
                    ? "Backup restored successfully!"
                    : "Could not read backup file."
            }
        }
        .alert("Set App Passcode", isPresented: $showPasscodeSetup) {
            SecureField("4+ digit passcode", text: $passcodeDraft)
            Button("Save") {
                if passcodeDraft.count >= 4 {
                    let (hash, salt) = SecurityService.makePasscodeHash(passcode: passcodeDraft)
                    settings.appPasscodeHash = hash
                    settings.appPasscodeSalt = salt
                    settings.appLockEnabled = true
                    passcodeDraft = ""
                    VellumTheme.successHaptic()
                }
            }
            Button("Cancel", role: .cancel) { passcodeDraft = "" }
        }
    }
}
