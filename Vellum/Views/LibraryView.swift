import SwiftUI
import UniformTypeIdentifiers

enum LibraryFilter: Hashable {
    case all
    case favorites
    case recents
    case whiteboards
    case pdfs
    case folder(UUID)
    case tag(UUID)
}

enum LibrarySortMode: String, CaseIterable, Identifiable {
    case recent = "Recently Opened"
    case modified = "Last Modified"
    case title = "Title A–Z"

    var id: String { rawValue }
}

/// Luxury bookshelf view with tactile rendered covers, nested folders, tags, sorting,
/// grid/list switching, PDF import, and instant lock/favorite/duplicate actions.
struct LibraryView: View {
    @ObservedObject var store: StorageManager
    @ObservedObject var settings: AppSettings
    var filter: LibraryFilter
    var onOpenNotebook: (Notebook) -> Void
    var onOpenStudyHub: () -> Void
    var onOpenSearch: () -> Void

    @State private var searchText = ""
    @State private var sortMode: LibrarySortMode = .recent
    @State private var isGridView = true
    @State private var showNewNotebook = false
    @State private var showPDFImporter = false
    @State private var showNewFolder = false
    @State private var newFolderName = ""
    @State private var notebookToUnlock: Notebook?
    @State private var passcodeInput = ""
    @State private var unlockError = false
    @State private var notebookToLock: Notebook?
    @State private var lockSetupCode = ""

    private var filteredNotebooks: [Notebook] {
        var list = store.notebooks
        switch filter {
        case .all: break
        case .favorites: list = list.filter(\.isFavorite)
        case .recents:
            list = list.sorted { $0.lastOpenedAt > $1.lastOpenedAt }
            list = Array(list.prefix(12))
        case .whiteboards: list = list.filter(\.isWhiteboard)
        case .pdfs: list = list.filter { $0.sourcePDFName != nil }
        case .folder(let id): list = list.filter { $0.folderID == id }
        case .tag(let id): list = list.filter { $0.tagIDs.contains(id) }
        }

        if !searchText.trimmingCharacters(in: .whitespaces).isEmpty {
            let q = searchText.lowercased()
            list = list.filter {
                $0.title.lowercased().contains(q) ||
                $0.subtitle.lowercased().contains(q) ||
                $0.combinedSearchableText.lowercased().contains(q)
            }
        }

        switch sortMode {
        case .recent: return list.sorted { $0.lastOpenedAt > $1.lastOpenedAt }
        case .modified: return list.sorted { $0.modifiedAt > $1.modifiedAt }
        case .title: return list.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        }
    }

    private var currentTitle: String {
        switch filter {
        case .all: return "Library"
        case .favorites: return "Favorites"
        case .recents: return "Recents"
        case .whiteboards: return "Whiteboards"
        case .pdfs: return "PDFs & Docs"
        case .folder(let id): return store.folders.first(where: { $0.id == id })?.name ?? "Folder"
        case .tag(let id): return "#" + (store.tags.first(where: { $0.id == id })?.name ?? "Tag")
        }
    }

    private var childFolders: [Folder] {
        switch filter {
        case .all: return store.folders.filter { $0.parentID == nil }
        case .folder(let id): return store.folders.filter { $0.parentID == id }
        default: return []
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                // Hero header strip (compact editorial greeting)
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(currentTitle)
                            .font(VellumTheme.serifTitle(32, weight: .semibold))
                            .foregroundStyle(VellumTheme.inkPrimary)
                        Text("\(filteredNotebooks.count) notebook\(filteredNotebooks.count == 1 ? "" : "s") · Local-first archive")
                            .font(.subheadline)
                            .foregroundStyle(VellumTheme.inkSecondary)
                    }
                    Spacer()

                    HStack(spacing: 8) {
                        Button {
                            showPDFImporter = true
                        } label: {
                            Label("Import PDF", systemImage: "doc.badge.plus")
                                .font(.subheadline.weight(.medium))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(VellumTheme.surfacePrimary, in: Capsule())
                                .overlay(Capsule().strokeBorder(VellumTheme.subtleBorder, lineWidth: 1))
                        }
                        .buttonStyle(.plain)

                        Button {
                            showNewNotebook = true
                        } label: {
                            Label("New", systemImage: "plus")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(VellumTheme.sapphire, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal)

                // Quick action banner for due flashcards
                let dueCount = store.dueCards().count
                if case .all = filter, dueCount > 0 {
                    Button(action: onOpenStudyHub) {
                        HStack(spacing: 14) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(VellumTheme.sage.opacity(0.16))
                                    .frame(width: 44, height: 44)
                                Image(systemName: "rectangle.stack.badge.play.fill")
                                    .font(.system(size: 19))
                                    .foregroundStyle(VellumTheme.sage)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(dueCount) flashcard\(dueCount == 1 ? "" : "s") due for review")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(VellumTheme.inkPrimary)
                                Text("Keep your spaced repetition streak sharp in Study Hub")
                                    .font(.caption)
                                    .foregroundStyle(VellumTheme.inkSecondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(VellumTheme.inkTertiary)
                        }
                        .padding(14)
                        .vellumCard(cornerRadius: 16)
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal)
                }

                // Folders Row
                if !childFolders.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Folders")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(VellumTheme.inkSecondary)
                            .textCase(.uppercase)
                            .tracking(0.6)
                            .padding(.horizontal)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(childFolders) { folder in
                                    let count = store.notebooks.filter { $0.folderID == folder.id }.count
                                    HStack(spacing: 10) {
                                        Image(systemName: folder.iconName)
                                            .font(.system(size: 16))
                                            .foregroundStyle(Color(hexString: folder.colorHex))
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(folder.name)
                                                .font(.subheadline.weight(.semibold))
                                                .foregroundStyle(VellumTheme.inkPrimary)
                                            Text("\(count) items")
                                                .font(.caption2)
                                                .foregroundStyle(VellumTheme.inkSecondary)
                                        }
                                    }
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 10)
                                    .vellumCard(cornerRadius: 14)
                                }
                            }
                            .padding(.horizontal)
                        }
                    }
                }

                // Sort / Layout Controls
                HStack {
                    Text(filteredNotebooks.isEmpty ? "No Notebooks" : "Notebooks")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(VellumTheme.inkSecondary)
                        .textCase(.uppercase)
                        .tracking(0.6)
                    Spacer()
                    Menu {
                        ForEach(LibrarySortMode.allCases) { mode in
                            Button {
                                sortMode = mode
                            } label: {
                                Label(mode.rawValue, systemImage: sortMode == mode ? "checkmark" : "")
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(sortMode.rawValue)
                            Image(systemName: "arrow.up.arrow.down")
                        }
                        .font(.caption.weight(.medium))
                        .foregroundStyle(VellumTheme.inkSecondary)
                    }

                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) { isGridView.toggle() }
                    } label: {
                        Image(systemName: isGridView ? "list.bullet" : "square.grid.2x2")
                            .font(.subheadline)
                            .foregroundStyle(VellumTheme.inkSecondary)
                            .frame(width: 28, height: 28)
                    }
                }
                .padding(.horizontal)

                // Notebooks Grid or List
                if filteredNotebooks.isEmpty {
                    VStack(spacing: 14) {
                        Image(systemName: "book.closed")
                            .font(.system(size: 40, weight: .light))
                            .foregroundStyle(VellumTheme.inkTertiary)
                        Text("Your shelf is ready")
                            .font(VellumTheme.serifTitle(20))
                            .foregroundStyle(VellumTheme.inkPrimary)
                        Text("Create a notebook, infinite whiteboard, or import a PDF to start writing.")
                            .font(.subheadline)
                            .foregroundStyle(VellumTheme.inkSecondary)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: 300)
                        Button {
                            showNewNotebook = true
                        } label: {
                            Label("Create Notebook", systemImage: "plus")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 18)
                                .padding(.vertical, 10)
                                .background(VellumTheme.sapphire, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 60)
                } else if isGridView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 158, maximum: 200), spacing: 18)], spacing: 24) {
                        ForEach(filteredNotebooks) { notebook in
                            notebookGridCard(notebook)
                        }
                    }
                    .padding(.horizontal)
                } else {
                    LazyVStack(spacing: 10) {
                        ForEach(filteredNotebooks) { notebook in
                            notebookListRow(notebook)
                        }
                    }
                    .padding(.horizontal)
                }
            }
            .padding(.top, 10)
            .padding(.bottom, 36)
        }
        .background(VellumTheme.appBackground)
        .searchable(text: $searchText, prompt: "Filter titles, tags, or OCR text")
        .toolbar {
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                Button(action: onOpenSearch) {
                    Image(systemName: "magnifyingglass")
                }
                Button {
                    showNewFolder = true
                } label: {
                    Image(systemName: "folder.badge.plus")
                }
            }
        }
        .sheet(isPresented: $showNewNotebook) {
            NewNotebookSheet(store: store, defaultFolderID: currentFolderID) { created in
                onOpenNotebook(created)
            }
        }
        .fileImporter(
            isPresented: $showPDFImporter,
            allowedContentTypes: [.pdf],
            allowsMultipleSelection: false
        ) { result in
            if case .success(let urls) = result, let url = urls.first {
                if let imported = PDFDocumentService.shared.importPDF(from: url) {
                    let nb = store.createPDFNotebook(title: imported.title, filename: imported.filename, pageCount: imported.pageCount, folderID: currentFolderID)
                    VellumTheme.successHaptic()
                    onOpenNotebook(nb)
                }
            }
        }
        .alert("New Folder", isPresented: $showNewFolder) {
            TextField("Folder name", text: $newFolderName)
            Button("Create") {
                if !newFolderName.trimmingCharacters(in: .whitespaces).isEmpty {
                    _ = store.createFolder(name: newFolderName.trimmingCharacters(in: .whitespaces), parentID: currentFolderID)
                }
                newFolderName = ""
            }
            Button("Cancel", role: .cancel) { newFolderName = "" }
        }
        .alert("Unlock Notebook", isPresented: Binding(get: { notebookToUnlock != nil }, set: { if !$0 { notebookToUnlock = nil } })) {
            SecureField("Passcode", text: $passcodeInput)
            Button("Unlock") {
                guard let nb = notebookToUnlock else { return }
                if SecurityService.verify(passcode: passcodeInput, hash: nb.passcodeHash, salt: nb.passcodeSalt) {
                    store.unlockedNotebookIDs.insert(nb.id)
                    passcodeInput = ""
                    unlockError = false
                    notebookToUnlock = nil
                    onOpenNotebook(nb)
                } else {
                    unlockError = true
                }
            }
            Button("Cancel", role: .cancel) {
                passcodeInput = ""
                notebookToUnlock = nil
            }
        } message: {
            Text(unlockError ? "Incorrect passcode. Please try again." : "Enter the passcode to open this protected notebook.")
        }
        .alert("Lock Notebook", isPresented: Binding(get: { notebookToLock != nil }, set: { if !$0 { notebookToLock = nil } })) {
            SecureField("Set 4+ digit passcode", text: $lockSetupCode)
            Button("Lock") {
                guard var nb = notebookToLock, lockSetupCode.count >= 4 else { return }
                let (hash, salt) = SecurityService.makePasscodeHash(passcode: lockSetupCode)
                nb.isLocked = true
                nb.passcodeHash = hash
                nb.passcodeSalt = salt
                store.updateNotebook(nb)
                store.unlockedNotebookIDs.remove(nb.id)
                lockSetupCode = ""
                notebookToLock = nil
                VellumTheme.successHaptic()
            }
            Button("Cancel", role: .cancel) {
                lockSetupCode = ""
                notebookToLock = nil
            }
        } message: {
            Text("Protect this notebook with a passcode and Face ID / Touch ID.")
        }
    }

    private var currentFolderID: UUID? {
        if case .folder(let id) = filter { return id }
        return nil
    }

    private func attemptOpen(_ notebook: Notebook) {
        if notebook.isLocked && !store.unlockedNotebookIDs.contains(notebook.id) {
            if SecurityService.canUseBiometrics {
                Task {
                    let ok = await SecurityService.authenticateWithBiometrics(reason: "Unlock \(notebook.title)")
                    if ok {
                        store.unlockedNotebookIDs.insert(notebook.id)
                        onOpenNotebook(notebook)
                    } else {
                        notebookToUnlock = notebook
                    }
                }
            } else {
                notebookToUnlock = notebook
            }
        } else {
            onOpenNotebook(notebook)
        }
    }

    private func notebookGridCard(_ nb: Notebook) -> some View {
        Button {
            attemptOpen(nb)
        } label: {
            VStack(alignment: .leading, spacing: 9) {
                NotebookCoverArt(notebook: nb)
                    .aspectRatio(0.76, contentMode: .fit)
                    .shadow(color: Color.black.opacity(0.14), radius: 10, x: 0, y: 6)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        if nb.isLocked {
                            Image(systemName: "lock.fill")
                                .font(.caption2)
                                .foregroundStyle(VellumTheme.brass)
                        }
                        Text(nb.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(VellumTheme.inkPrimary)
                            .lineLimit(1)
                    }
                    HStack(spacing: 6) {
                        Text(nb.isWhiteboard ? "Whiteboard" : "\(nb.pages.count)p")
                        Text("·")
                        Text(nb.modifiedAt.formatted(.relative(presentation: .named)))
                    }
                    .font(.caption2)
                    .foregroundStyle(VellumTheme.inkSecondary)
                    .lineLimit(1)
                }
            }
        }
        .buttonStyle(.plain)
        .contextMenu {
            notebookContextMenu(nb)
        }
    }

    private func notebookListRow(_ nb: Notebook) -> some View {
        Button {
            attemptOpen(nb)
        } label: {
            HStack(spacing: 14) {
                NotebookCoverArt(notebook: nb, compact: true)
                    .frame(width: 44, height: 58)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 5) {
                        Text(nb.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(VellumTheme.inkPrimary)
                        if nb.isFavorite {
                            Image(systemName: "star.fill").font(.caption2).foregroundStyle(VellumTheme.brass)
                        }
                        if nb.isLocked {
                            Image(systemName: "lock.fill").font(.caption2).foregroundStyle(VellumTheme.inkSecondary)
                        }
                    }
                    Text(nb.subtitle.isEmpty ? nb.defaultTemplate.displayName : nb.subtitle)
                        .font(.caption)
                        .foregroundStyle(VellumTheme.inkSecondary)
                        .lineLimit(1)
                }
                Spacer()
                Text("\(nb.pages.count)p")
                    .font(VellumTheme.mono(11))
                    .foregroundStyle(VellumTheme.inkTertiary)
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(VellumTheme.inkTertiary)
            }
            .padding(12)
            .vellumCard(cornerRadius: 14)
        }
        .buttonStyle(.plain)
        .contextMenu {
            notebookContextMenu(nb)
        }
    }

    @ViewBuilder
    private func notebookContextMenu(_ nb: Notebook) -> some View {
        Button {
            store.toggleFavorite(nb.id)
        } label: {
            Label(nb.isFavorite ? "Remove Favorite" : "Favorite", systemImage: nb.isFavorite ? "star.slash" : "star")
        }
        Button {
            store.duplicateNotebook(nb)
        } label: {
            Label("Duplicate", systemImage: "doc.on.doc")
        }
        if nb.isLocked {
            Button {
                var copy = nb
                copy.isLocked = false
                copy.passcodeHash = nil
                copy.passcodeSalt = nil
                store.updateNotebook(copy)
            } label: {
                Label("Remove Lock", systemImage: "lock.open")
            }
        } else {
            Button {
                notebookToLock = nb
            } label: {
                Label("Lock with Passcode", systemImage: "lock")
            }
        }
        if let pdfURL = PDFDocumentService.shared.exportNotebookAsPDF(notebook: nb) {
            ShareLink(item: pdfURL) {
                Label("Export PDF", systemImage: "square.and.arrow.up")
            }
        }
        Divider()
        Button(role: .destructive) {
            store.deleteNotebook(nb)
        } label: {
            Label("Delete", systemImage: "trash")
        }
    }
}

/// Luxury rendered book cover with spine binding, subtle embossed frame, brass bookmark ribbon, and typography.
struct NotebookCoverArt: View {
    let notebook: Notebook
    var compact: Bool = false

    var body: some View {
        let style = notebook.coverStyle
        let textColor = style.isLightCover ? Color(hexString: "#1A1A1F") : Color.white
        let accent = Color(hexString: style.accentHex)

        ZStack(alignment: .leading) {
            RoundedRectangle(cornerRadius: compact ? 6 : 12, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(hexString: style.primaryHex),
                            Color(hexString: style.primaryHex).opacity(0.84)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            // Tactile spine binding strip
            Rectangle()
                .fill(Color.black.opacity(style.isLightCover ? 0.08 : 0.24))
                .frame(width: compact ? 6 : 14)

            if !compact {
                // Fine editorial double-rule border
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(accent.opacity(0.32), lineWidth: 1)
                    .padding(.leading, 22)
                    .padding(.trailing, 12)
                    .padding(.vertical, 12)

                // Favorite ribbon
                if notebook.isFavorite {
                    VStack {
                        HStack {
                            Spacer()
                            Image(systemName: "bookmark.fill")
                                .font(.system(size: 16))
                                .foregroundStyle(VellumTheme.brass)
                                .padding(.trailing, 18)
                                .padding(.top, -1)
                        }
                        Spacer()
                    }
                }

                // Cover Typography
                VStack(alignment: .leading, spacing: 6) {
                    Spacer()
                    if notebook.isWhiteboard {
                        Image(systemName: "infinity")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(accent)
                    } else if notebook.sourcePDFName != nil {
                        Text("PDF")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(accent)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(accent.opacity(0.18), in: Capsule())
                    }
                    Text(notebook.title)
                        .font(VellumTheme.serifTitle(16, weight: .semibold))
                        .foregroundStyle(textColor)
                        .lineLimit(3)
                        .multilineTextAlignment(.leading)

                    Rectangle()
                        .fill(accent.opacity(0.65))
                        .frame(width: 24, height: 1.5)

                    Text(notebook.defaultTemplate.displayName)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(textColor.opacity(0.72))
                    Spacer()
                }
                .padding(.leading, 30)
                .padding(.trailing, 18)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: compact ? 6 : 12, style: .continuous))
    }
}
