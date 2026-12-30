import SwiftUI
import UIKit

/// Live mini-rendered vector paper template preview thumbnail for NewNotebookSheet.
struct TemplatePreviewThumbnail: View {
    let template: PaperTemplate
    let tone: PaperTone

    var body: some View {
        let img = renderMini()
        Image(uiImage: img)
            .resizable()
            .scaledToFit()
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
    }

    private func renderMini() -> UIImage {
        let size = CGSize(width: 164, height: 212)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            ctx.cgContext.scaleBy(x: 0.2, y: 0.2)
            PaperTemplateRenderer.draw(template: template, tone: tone, in: ctx.cgContext, rect: CGRect(x: 0, y: 0, width: 820, height: 1060))
        }
    }
}

/// Studio-quality notebook creator featuring real vector mini-rendered template previews!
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
                            TextField("Course or subtitle (optional)", text: $subtitle)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Toggle("Infinite Whiteboard", isOn: $isWhiteboard)
                                .font(.subheadline)
                        }
                    }
                    .padding(.vertical, 6)
                }

                Section("Cover Edition") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(CoverStyle.allCases) { style in
                                Button {
                                    coverStyle = style; VellumTheme.selectionHaptic()
                                } label: {
                                    VStack(spacing: 4) {
                                        RoundedRectangle(cornerRadius: 8)
                                            .fill(LinearGradient(colors: [Color(hexString: style.primaryHex), Color(hexString: style.secondaryHex)], startPoint: .topLeading, endPoint: .bottomTrailing))
                                            .frame(width: 44, height: 56)
                                            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(coverStyle == style ? VellumTheme.sapphire : Color.black.opacity(0.15), lineWidth: coverStyle == style ? 3 : 1))
                                        Text(style.displayName).font(.system(size: 10)).foregroundStyle(VellumTheme.inkPrimary)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section("Paper Tone") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(PaperTone.allCases) { tone in
                                Button {
                                    paperTone = tone; VellumTheme.selectionHaptic()
                                } label: {
                                    VStack(spacing: 4) {
                                        RoundedRectangle(cornerRadius: 8)
                                            .fill(Color(hexString: tone.backgroundHex))
                                            .frame(width: 48, height: 34)
                                            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(paperTone == tone ? VellumTheme.sapphire : Color.gray.opacity(0.35), lineWidth: paperTone == tone ? 2.5 : 1))
                                        Text(tone.displayName).font(.system(size: 10)).foregroundStyle(VellumTheme.inkPrimary)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section("Paper Template (Live Previews)") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 12)], spacing: 14) {
                        ForEach(PaperTemplate.allCases) { tmpl in
                            Button {
                                template = tmpl; VellumTheme.selectionHaptic()
                            } label: {
                                VStack(spacing: 5) {
                                    TemplatePreviewThumbnail(template: tmpl, tone: paperTone)
                                        .frame(width: 74, height: 96)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                                .strokeBorder(template == tmpl ? VellumTheme.sapphire : Color.black.opacity(0.14), lineWidth: template == tmpl ? 3 : 1)
                                        )
                                        .shadow(color: .black.opacity(0.08), radius: 4, y: 2)
                                    Text(tmpl.displayName)
                                        .font(.system(size: 10, weight: template == tmpl ? .bold : .medium))
                                        .foregroundStyle(template == tmpl ? VellumTheme.sapphire : VellumTheme.inkPrimary)
                                        .lineLimit(1)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 6)
                }

                if !isWhiteboard {
                    Section("Orientation") {
                        Picker("Page Orientation", selection: $orientation) {
                            ForEach(PageOrientation.allCases) { o in Text(o.displayName).tag(o) }
                        }
                        .pickerStyle(.segmented)
                    }
                }

                if !store.folders.isEmpty || !store.tags.isEmpty {
                    Section("Folder & Tags") {
                        Picker("Folder", selection: $selectedFolderID) {
                            Text("None (Top Level)").tag(UUID?.none)
                            ForEach(store.folders) { folder in Text(folder.name).tag(UUID?.some(folder.id)) }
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
                                            .padding(.horizontal, 10).padding(.vertical, 5)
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
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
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
            .onAppear { selectedFolderID = defaultFolderID }
        }
    }
}
