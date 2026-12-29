import SwiftUI

// MARK: - Layers Manager Panel

struct LayersPanelView: View {
    @Binding var page: NotePage
    @Binding var activeLayerID: UUID?
    var onCommit: () -> Void

    @State private var newLayerName = ""

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(Array(page.layers.enumerated().reversed()), id: \.element.id) { idx, layer in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 10) {
                                Button {
                                    page.layers[idx].isVisible.toggle()
                                    onCommit()
                                } label: {
                                    Image(systemName: layer.isVisible ? "eye.fill" : "eye.slash")
                                        .foregroundStyle(layer.isVisible ? VellumTheme.sapphire : VellumTheme.inkTertiary)
                                }
                                .buttonStyle(.plain)

                                Button {
                                    activeLayerID = layer.id
                                    VellumTheme.selectionHaptic()
                                } label: {
                                    HStack {
                                        Text(layer.name)
                                            .font(.subheadline.weight(activeLayerID == layer.id ? .bold : .regular))
                                            .foregroundStyle(VellumTheme.inkPrimary)
                                        if activeLayerID == layer.id {
                                            Text("ACTIVE")
                                                .font(.system(size: 9, weight: .bold))
                                                .foregroundStyle(.white)
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(VellumTheme.sapphire, in: Capsule())
                                        }
                                        Spacer()
                                        Text("\(page.strokes.filter { $0.layerID == layer.id }.count) strokes")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                .buttonStyle(.plain)

                                Button {
                                    page.layers[idx].isLocked.toggle()
                                    onCommit()
                                } label: {
                                    Image(systemName: layer.isLocked ? "lock.fill" : "lock.open")
                                        .font(.caption)
                                        .foregroundStyle(layer.isLocked ? VellumTheme.brass : VellumTheme.inkTertiary)
                                }
                                .buttonStyle(.plain)
                            }

                            HStack(spacing: 8) {
                                Text("Opacity")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                Slider(value: $page.layers[idx].opacity, in: 0.1...1.0)
                                    .onChange(of: page.layers[idx].opacity) { _ in onCommit() }
                                Text("\(Int(layer.opacity * 100))%")
                                    .font(VellumTheme.mono(10))
                                    .frame(width: 34, alignment: .trailing)
                            }
                        }
                        .padding(.vertical, 4)
                        .swipeActions {
                            if page.layers.count > 1 {
                                Button(role: .destructive) {
                                    let removedID = layer.id
                                    page.strokes.removeAll { $0.layerID == removedID }
                                    page.layers.remove(at: idx)
                                    activeLayerID = page.layers.first?.id
                                    onCommit()
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                        }
                    }
                } header: {
                    Text("Stack (Top renders above)")
                }

                Section("Add New Layer") {
                    HStack {
                        TextField("e.g. Highlights, Diagrams", text: $newLayerName)
                        Button("Add") {
                            let name = newLayerName.trimmingCharacters(in: .whitespaces)
                            let layer = InkLayer(
                                name: name.isEmpty ? "Layer \(page.layers.count + 1)" : name,
                                order: page.layers.count
                            )
                            page.layers.append(layer)
                            activeLayerID = layer.id
                            newLayerName = ""
                            onCommit()
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }
            }
            .navigationTitle("Layers")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

// MARK: - Pages Organizer

struct PagesOrganizerView: View {
    @Binding var notebook: Notebook
    @Binding var currentPageIndex: Int
    var onCommit: () -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var showTemplatePicker = false

    var body: some View {
        NavigationStack {
            List {
                ForEach(Array(notebook.pages.enumerated()), id: \.element.id) { idx, page in
                    HStack(spacing: 14) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 6)
                                .fill(Color(hexString: page.paperTone.backgroundHex))
                                .frame(width: 48, height: 62)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6)
                                        .strokeBorder(idx == currentPageIndex ? VellumTheme.sapphire : Color.gray.opacity(0.35), lineWidth: idx == currentPageIndex ? 2.5 : 1)
                                )
                            Image(systemName: page.template.systemIcon)
                                .font(.system(size: 16))
                                .foregroundStyle(Color(hexString: page.paperTone.lineHex))
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 5) {
                                Text("Page \(idx + 1)")
                                    .font(.subheadline.weight(.semibold))
                                if page.isBookmarked {
                                    Image(systemName: "bookmark.fill")
                                        .font(.caption2)
                                        .foregroundStyle(VellumTheme.brass)
                                }
                            }
                            Text("\(page.template.displayName) · \(page.strokes.count) strokes")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button {
                            notebook.pages[idx].isBookmarked.toggle()
                            onCommit()
                        } label: {
                            Image(systemName: page.isBookmarked ? "bookmark.fill" : "bookmark")
                                .foregroundStyle(VellumTheme.brass)
                        }
                        .buttonStyle(.plain)

                        Button {
                            var copy = page
                            copy.id = UUID()
                            copy.index = idx + 1
                            notebook.pages.insert(copy, at: idx + 1)
                            reindex()
                            onCommit()
                        } label: {
                            Image(systemName: "plus.square.on.square")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        currentPageIndex = idx
                        dismiss()
                    }
                }
                .onDelete { offsets in
                    guard notebook.pages.count > 1 else { return }
                    notebook.pages.remove(atOffsets: offsets)
                    reindex()
                    currentPageIndex = min(currentPageIndex, notebook.pages.count - 1)
                    onCommit()
                }
                .onMove { from, to in
                    notebook.pages.move(fromOffsets: from, toOffset: to)
                    reindex()
                    onCommit()
                }
            }
            .navigationTitle("Pages (\(notebook.pages.count))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    EditButton()
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        let newPage = NotePage(
                            index: notebook.pages.count,
                            template: notebook.defaultTemplate,
                            paperTone: notebook.defaultPaperTone,
                            isInfiniteCanvas: notebook.isWhiteboard
                        )
                        notebook.pages.append(newPage)
                        currentPageIndex = notebook.pages.count - 1
                        onCommit()
                    } label: {
                        Label("Add Page", systemImage: "plus")
                    }
                }
            }
        }
    }

    private func reindex() {
        for i in notebook.pages.indices {
            notebook.pages[i].index = i
        }
    }
}

// MARK: - Stickers & Stamps Studio

struct StickersPickerView: View {
    var onInsert: (String, Bool, String) -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var customStamp = "IMPORTANT"
    @State private var stampColor = "#2B50EC"

    private let academicEmojis = ["⭐️", "💡", "📌", "✅", "⚠️", "❓", "🔥", "🎯", "📚", "🧠", "⏱️", "💎", "🔬", "📐", "📝", "🚀", "✨", "❤️", "🌿", "🎓", "🔑", "⚡️", "📊", "🧩"]
    private let presetStamps = ["EXAM", "KEY CONCEPT", "TODO", "REVIEW", "APPROVED", "MEMORIZE", "DRAFT", "Q&A"]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Custom Stamp")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        HStack {
                            TextField("Stamp text", text: $customStamp)
                                .textFieldStyle(.roundedBorder)
                            Button("Insert") {
                                if !customStamp.trimmingCharacters(in: .whitespaces).isEmpty {
                                    onInsert(customStamp.uppercased(), true, stampColor)
                                    dismiss()
                                }
                            }
                            .buttonStyle(.borderedProminent)
                        }
                        HStack(spacing: 10) {
                            ForEach(["#2B50EC", "#D14B3F", "#2A8C6A", "#C88A2E", "#6B4C9A"], id: \.self) { hex in
                                Circle()
                                    .fill(Color(hexString: hex))
                                    .frame(width: 24, height: 24)
                                    .overlay(Circle().strokeBorder(stampColor == hex ? Color.primary : .clear, lineWidth: 2))
                                    .onTapGesture { stampColor = hex }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Preset Stamps")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 110))], spacing: 10) {
                            ForEach(presetStamps, id: \.self) { stamp in
                                Button {
                                    onInsert(stamp, true, stampColor)
                                    dismiss()
                                } label: {
                                    Text(stamp)
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(Color(hexString: stampColor))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 8)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 6)
                                                .strokeBorder(Color(hexString: stampColor), lineWidth: 1.8)
                                        )
                                }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Study Stickers")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 48))], spacing: 10) {
                            ForEach(academicEmojis, id: \.self) { emoji in
                                Button {
                                    onInsert(emoji, false, "#1A1A1F")
                                    dismiss()
                                } label: {
                                    Text(emoji)
                                        .font(.system(size: 30))
                                        .frame(width: 48, height: 48)
                                        .background(VellumTheme.surfaceSecondary, in: RoundedRectangle(cornerRadius: 12))
                                }
                            }
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("Stickers & Stamps")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }
}

// MARK: - Hyperlink Picker

struct HyperlinkPickerView: View {
    @ObservedObject var store: StorageManager
    var onSelect: (String, UUID, UUID) -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var label = ""

    var body: some View {
        NavigationStack {
            List {
                Section("Link Label") {
                    TextField("e.g. See Lecture 4 Diagram", text: $label)
                }
                ForEach(store.notebooks) { nb in
                    Section(nb.title) {
                        ForEach(nb.pages) { page in
                            Button {
                                let title = label.trimmingCharacters(in: .whitespaces).isEmpty
                                    ? "\(nb.title) · p.\(page.index + 1)"
                                    : label
                                onSelect(title, nb.id, page.id)
                                dismiss()
                            } label: {
                                HStack {
                                    Image(systemName: "link")
                                        .foregroundStyle(VellumTheme.sapphire)
                                    Text("Page \(page.index + 1) — \(page.template.displayName)")
                                        .foregroundStyle(VellumTheme.inkPrimary)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Insert Hyperlink")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}
