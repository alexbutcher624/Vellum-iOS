import SwiftUI

/// Studio-quality notebook creator with live cover preview, 22 templates, 8 paper tones,
/// page orientation, and infinite whiteboard toggle.
struct NewNotebookSheet: View {
    @ObservedObject var store: StorageManager
    var defaultFolderID: UUID?
    var onCreated: (Notebook) -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var subtitle = ""
    @State private var coverStyle: CoverStyle = .midnightIndigo
    @State private var template: PaperTemplate = .cornell
    @State private var paperTone: PaperTone = .warmAlabaster
    @State private var orientation: PageOrientation = .portrait
    @State private var isWhiteboard = false
    @State private var selectedFolderID: UUID?
    @State private var selectedTags: Set<UUID> = []

    var body: some View {
        NavigationStack {
            Form {
                // Live Preview Header
                Section {
                    HStack(spacing: 18) {
                        NotebookCoverArt(
                            notebook: Notebook(
                                title: title.isEmpty ? "Untitled" : title,
                                coverStyle: coverStyle,
                                defaultTemplate: template,
                                defaultPaperTone: paperTone,
                                isWhiteboard: isWhiteboard
                            )
                        )
                        .frame(width: 96, height: 126)
                        .shadow(color: .black.opacity(0.16), radius: 8, y: 4)

                        VStack(alignment: .leading, spacing: 10) {
                            TextField("Notebook Title", text: $title)
                                .font(VellumTheme.serifTitle(20))
                            TextField("Subtitle or course code (optional)", text: $subtitle)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Toggle("Infinite Whiteboard", isOn: $isWhiteboard)
                                .font(.subheadline)
                        }
                    }
                    .padding(.vertical, 6)
                }

                // Cover Style Swatches
                Section("Cover Edition") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(CoverStyle.allCases) { style in
                                Button {
                                    coverStyle = style
                                    VellumTheme.selectionHaptic()
                                } label: {
                                    VStack(spacing: 4) {
                                        RoundedRectangle(cornerRadius: 8)
                                            .fill(Color(hexString: style.primaryHex))
                                            .frame(width: 44, height: 56)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 8)
                                                    .strokeBorder(coverStyle == style ? VellumTheme.sapphire : Color.black.opacity(0.15), lineWidth: coverStyle == style ? 3 : 1)
                                            )
                                        Text(style.displayName)
                                            .font(.system(size: 10))
                                            .foregroundStyle(VellumTheme.inkPrimary)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                // Paper Tone
                Section("Paper Tone") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(PaperTone.allCases) { tone in
                                Button {
                                    paperTone = tone
                                    VellumTheme.selectionHaptic()
                                } label: {
                                    VStack(spacing: 4) {
                                        RoundedRectangle(cornerRadius: 8)
                                            .fill(Color(hexString: tone.backgroundHex))
                                            .frame(width: 48, height: 34)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 8)
                                                    .strokeBorder(paperTone == tone ? VellumTheme.sapphire : Color.gray.opacity(0.35), lineWidth: paperTone == tone ? 2.5 : 1)
                                            )
                                        Text(tone.displayName)
                                            .font(.system(size: 10))
                                            .foregroundStyle(VellumTheme.inkPrimary)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                // Template Picker
                Section("Paper Template (22 Styles)") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 98), spacing: 10)], spacing: 10) {
                        ForEach(PaperTemplate.allCases) { tmpl in
                            Button {
                                template = tmpl
                                VellumTheme.selectionHaptic()
                            } label: {
                                VStack(spacing: 5) {
                                    Image(systemName: tmpl.systemIcon)
                                        .font(.system(size: 20))
                                        .foregroundStyle(template == tmpl ? .white : VellumTheme.sapphire)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 44)
                                        .background(
                                            RoundedRectangle(cornerRadius: 10)
                                                .fill(template == tmpl ? VellumTheme.sapphire : VellumTheme.surfaceSecondary)
                                        )
                                    Text(tmpl.displayName)
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundStyle(VellumTheme.inkPrimary)
                                        .lineLimit(1)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }

                if !isWhiteboard {
                    Section("Orientation") {
                        Picker("Page Orientation", selection: $orientation) {
                            ForEach(PageOrientation.allCases) { o in
                                Text(o.displayName).tag(o)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                }

                if !store.folders.isEmpty {
                    Section("Folder & Tags") {
                        Picker("Folder", selection: $selectedFolderID) {
                            Text("None (Top Level)").tag(UUID?.none)
                            ForEach(store.folders) { folder in
                                Text(folder.name).tag(UUID?.some(folder.id))
                            }
                        }
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(store.tags) { tag in
                                    let active = selectedTags.contains(tag.id)
                                    Button {
                                        if active { selectedTags.remove(tag.id) } else { selectedTags.insert(tag.id) }
                                    } label: {
                                        Text("#\(tag.name)")
                                            .font(.caption.weight(.medium))
                                            .foregroundStyle(active ? .white : Color(hexString: tag.colorHex))
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 5)
                                            .background(active ? Color(hexString: tag.colorHex) : Color(hexString: tag.colorHex).opacity(0.14), in: Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("New Notebook")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") {
                        let nb = store.createNotebook(
                            title: title.trimmingCharacters(in: .whitespaces).isEmpty ? "Untitled Notebook" : title.trimmingCharacters(in: .whitespaces),
                            subtitle: subtitle,
                            folderID: selectedFolderID ?? defaultFolderID,
                            tagIDs: Array(selectedTags),
                            coverStyle: coverStyle,
                            template: template,
                            paperTone: paperTone,
                            orientation: orientation,
                            isWhiteboard: isWhiteboard
                        )
                        VellumTheme.successHaptic()
                        dismiss()
                        onCreated(nb)
                    }
                    .fontWeight(.semibold)
                }
            }
            .onAppear {
                selectedFolderID = defaultFolderID
            }
        }
    }
}
