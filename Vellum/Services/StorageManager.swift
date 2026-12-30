import Foundation
import Combine

/// Local-first persistence engine storing all notebooks, folders, tags, and flashcards
/// inside `Documents/VellumLibrary/` with ZERO restricted iCloud entitlements required.
@MainActor
final class StorageManager: ObservableObject {
    @Published var folders: [Folder] = []
    @Published var tags: [TagItem] = []
    @Published var notebooks: [Notebook] = []
    @Published var decks: [FlashcardDeck] = []
    @Published var flashcards: [Flashcard] = []

    @Published var unlockedNotebookIDs: Set<UUID> = []

    private struct LibrarySnapshot: Codable {
        var version: Int = 1
        var folders: [Folder]
        var tags: [TagItem]
        var notebooks: [Notebook]
        var decks: [FlashcardDeck]
        var flashcards: [Flashcard]
    }

    private var saveWorkItem: DispatchWorkItem?

    var libraryDirectory: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let dir = docs.appendingPathComponent("VellumLibrary", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private var snapshotURL: URL {
        libraryDirectory.appendingPathComponent("library.json")
    }

    init() {
        load()
    }

    func load() {
        if FileManager.default.fileExists(atPath: snapshotURL.path),
           let data = try? Data(contentsOf: snapshotURL),
           let decoded = try? JSONDecoder().decode(LibrarySnapshot.self, from: data) {
            folders = decoded.folders
            tags = decoded.tags
            notebooks = decoded.notebooks
            decks = decoded.decks
            flashcards = decoded.flashcards
        } else {
            seedWelcomeLibrary()
            saveNow()
        }
    }

    func scheduleSave() {
        saveWorkItem?.cancel()
        let item = DispatchWorkItem { [weak self] in
            Task { @MainActor [weak self] in
                self?.saveNow()
            }
        }
        saveWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45, execute: item)
    }

    func saveNow() {
        let snapshot = LibrarySnapshot(
            folders: folders,
            tags: tags,
            notebooks: notebooks,
            decks: decks,
            flashcards: flashcards
        )
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted]
            let data = try encoder.encode(snapshot)
            try data.write(to: snapshotURL, options: .atomic)
        } catch {
            print("Vellum save error: \(error)")
        }
    }

    func exportBackupFile() -> URL? {
        saveNow()
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd-HHmm"
        let backupURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("Vellum-Backup-\(df.string(from: Date())).vellum.json")
        do {
            if FileManager.default.fileExists(atPath: backupURL.path) {
                try FileManager.default.removeItem(at: backupURL)
            }
            try FileManager.default.copyItem(at: snapshotURL, to: backupURL)
            return backupURL
        } catch {
            return nil
        }
    }

    func importBackupFile(from url: URL) -> Bool {
        let didAccess = url.startAccessingSecurityScopedResource()
        defer { if didAccess { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(LibrarySnapshot.self, from: data) else {
            return false
        }
        folders = decoded.folders
        tags = decoded.tags
        notebooks = decoded.notebooks
        decks = decoded.decks
        flashcards = decoded.flashcards
        saveNow()
        return true
    }

    // MARK: - Folder & Tag CRUD

    func createFolder(name: String, parentID: UUID? = nil, colorHex: String = "#2B50EC", iconName: String = "folder.fill") -> Folder {
        let folder = Folder(name: name, parentID: parentID, iconName: iconName, colorHex: colorHex, sortOrder: folders.count)
        folders.append(folder)
        scheduleSave()
        return folder
    }

    func deleteFolder(_ folder: Folder) {
        for idx in notebooks.indices where notebooks[idx].folderID == folder.id {
            notebooks[idx].folderID = nil
        }
        for idx in folders.indices where folders[idx].parentID == folder.id {
            folders[idx].parentID = folder.parentID
        }
        folders.removeAll { $0.id == folder.id }
        scheduleSave()
    }

    func createTag(name: String, colorHex: String = "#C88A2E") -> TagItem {
        let tag = TagItem(name: name, colorHex: colorHex)
        tags.append(tag)
        scheduleSave()
        return tag
    }

    func deleteTag(_ tag: TagItem) {
        tags.removeAll { $0.id == tag.id }
        for idx in notebooks.indices {
            notebooks[idx].tagIDs.removeAll { $0 == tag.id }
        }
        scheduleSave()
    }

    // MARK: - Notebook CRUD

    @discardableResult
    func createNotebook(
        title: String,
        subtitle: String = "",
        folderID: UUID? = nil,
        tagIDs: [UUID] = [],
        coverStyle: CoverStyle = .midnightIndigo,
        template: PaperTemplate = .cornell,
        paperTone: PaperTone = .warmAlabaster,
        orientation: PageOrientation = .portrait,
        isWhiteboard: Bool = false
    ) -> Notebook {
        let firstPage = NotePage(index: 0, template: template, paperTone: paperTone, isInfiniteCanvas: isWhiteboard)
        let nb = Notebook(
            title: title.isEmpty ? "Untitled Notebook" : title,
            subtitle: subtitle,
            folderID: folderID,
            tagIDs: tagIDs,
            coverStyle: coverStyle,
            defaultTemplate: template,
            defaultPaperTone: paperTone,
            orientation: orientation,
            isWhiteboard: isWhiteboard,
            pages: [firstPage]
        )
        notebooks.insert(nb, at: 0)
        scheduleSave()
        return nb
    }

    func createPDFNotebook(title: String, filename: String, pageCount: Int, folderID: UUID? = nil) -> Notebook {
        let pages: [NotePage] = (0..<pageCount).map { i in
            NotePage(
                index: i,
                template: .blank,
                paperTone: .pureWhite,
                pdfFilename: filename,
                pdfPageIndex: i
            )
        }
        let nb = Notebook(
            title: title,
            subtitle: "PDF Document · \(pageCount) pages",
            folderID: folderID,
            coverStyle: .slateMinimal,
            defaultTemplate: .blank,
            defaultPaperTone: .pureWhite,
            orientation: .portrait,
            sourcePDFName: filename,
            pages: pages
        )
        notebooks.insert(nb, at: 0)
        scheduleSave()
        return nb
    }

    func updateNotebook(_ notebook: Notebook) {
        guard let idx = notebooks.firstIndex(where: { $0.id == notebook.id }) else { return }
        var updated = notebook
        updated.modifiedAt = Date()
        notebooks[idx] = updated
        scheduleSave()
    }

    func deleteNotebook(_ notebook: Notebook) {
        notebooks.removeAll { $0.id == notebook.id }
        unlockedNotebookIDs.remove(notebook.id)
        scheduleSave()
    }

    func duplicateNotebook(_ notebook: Notebook) {
        var copy = notebook
        copy.id = UUID()
        copy.title = "\(notebook.title) Copy"
        copy.createdAt = Date()
        copy.modifiedAt = Date()
        copy.pages = copy.pages.map { p in
            var np = p
            np.id = UUID()
            return np
        }
        notebooks.insert(copy, at: 0)
        scheduleSave()
    }

    func toggleFavorite(_ notebookID: UUID) {
        guard let idx = notebooks.firstIndex(where: { $0.id == notebookID }) else { return }
        notebooks[idx].isFavorite.toggle()
        scheduleSave()
    }

    func markOpened(_ notebookID: UUID) {
        guard let idx = notebooks.firstIndex(where: { $0.id == notebookID }) else { return }
        notebooks[idx].lastOpenedAt = Date()
        scheduleSave()
    }

    // MARK: - Flashcards CRUD

    func createDeck(title: String, description: String = "", colorHex: String = "#2B50EC", notebookID: UUID? = nil) -> FlashcardDeck {
        let deck = FlashcardDeck(title: title, description: description, colorHex: colorHex, notebookID: notebookID)
        decks.insert(deck, at: 0)
        scheduleSave()
        return deck
    }

    func addFlashcard(deckID: UUID, front: String, back: String, sourceNotebookID: UUID? = nil, sourcePageID: UUID? = nil) {
        let card = Flashcard(deckID: deckID, front: front, back: back, sourceNotebookID: sourceNotebookID, sourcePageID: sourcePageID)
        flashcards.append(card)
        scheduleSave()
    }

    func reviewFlashcard(_ cardID: UUID, quality: Int) {
        guard let idx = flashcards.firstIndex(where: { $0.id == cardID }) else { return }
        flashcards[idx].applyReview(quality: quality)
        scheduleSave()
    }

    func deleteDeck(_ deck: FlashcardDeck) {
        decks.removeAll { $0.id == deck.id }
        flashcards.removeAll { $0.deckID == deck.id }
        scheduleSave()
    }

    func deleteFlashcard(_ card: Flashcard) {
        flashcards.removeAll { $0.id == card.id }
        scheduleSave()
    }

    func cards(for deckID: UUID) -> [Flashcard] {
        flashcards.filter { $0.deckID == deckID }
    }

    func dueCards(for deckID: UUID? = nil) -> [Flashcard] {
        flashcards.filter { card in
            card.isDue && (deckID == nil || card.deckID == deckID)
        }
    }

    // MARK: - Global Search

    func search(query: String) -> [SearchHit] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        let q = trimmed.lowercased()
        var hits: [SearchHit] = []

        for nb in notebooks {
            if nb.title.lowercased().contains(q) || nb.subtitle.lowercased().contains(q) {
                hits.append(SearchHit(
                    notebookID: nb.id,
                    notebookTitle: nb.title,
                    pageID: nb.pages.first?.id,
                    pageNumber: 1,
                    snippet: nb.subtitle.isEmpty ? "Title match" : nb.subtitle,
                    sourceLabel: "Notebook"
                ))
            }
            for page in nb.pages {
                if let box = page.textBoxes.first(where: { $0.text.lowercased().contains(q) }) {
                    hits.append(SearchHit(
                        notebookID: nb.id,
                        notebookTitle: nb.title,
                        pageID: page.id,
                        pageNumber: page.index + 1,
                        snippet: makeSnippet(box.text, around: q),
                        sourceLabel: "Typed Note"
                    ))
                } else if page.ocrText.lowercased().contains(q) {
                    hits.append(SearchHit(
                        notebookID: nb.id,
                        notebookTitle: nb.title,
                        pageID: page.id,
                        pageNumber: page.index + 1,
                        snippet: makeSnippet(page.ocrText, around: q),
                        sourceLabel: "Handwriting OCR"
                    ))
                }
                if let comment = page.comments.first(where: { $0.text.lowercased().contains(q) }) {
                    hits.append(SearchHit(
                        notebookID: nb.id,
                        notebookTitle: nb.title,
                        pageID: page.id,
                        pageNumber: page.index + 1,
                        snippet: makeSnippet(comment.text, around: q),
                        sourceLabel: "Comment"
                    ))
                }
            }
            for rec in nb.recordings {
                if let seg = rec.transcript.first(where: { $0.text.lowercased().contains(q) }) {
                    hits.append(SearchHit(
                        notebookID: nb.id,
                        notebookTitle: nb.title,
                        pageID: nb.pages.first?.id,
                        pageNumber: nil,
                        snippet: makeSnippet(seg.text, around: q),
                        sourceLabel: "Transcript"
                    ))
                }
            }
        }
        return hits
    }

    private func makeSnippet(_ text: String, around needle: String) -> String {
        let lower = text.lowercased()
        guard let range = lower.range(of: needle) else {
            return String(text.prefix(110))
        }
        let dist = lower.distance(from: lower.startIndex, to: range.lowerBound)
        let startOffset = max(0, dist - 28)
        let start = text.index(text.startIndex, offsetBy: startOffset, limitedBy: text.endIndex) ?? text.startIndex
        let end = text.index(start, offsetBy: 100, limitedBy: text.endIndex) ?? text.endIndex
        let prefix = startOffset > 0 ? "…" : ""
        let suffix = end < text.endIndex ? "…" : ""
        return prefix + text[start..<end].replacingOccurrences(of: "\n", with: " ") + suffix
    }

    // MARK: - Rich First-Launch Welcome Content

    private func seedWelcomeLibrary() {
        let studyFolder = Folder(name: "University", iconName: "graduationcap.fill", colorHex: "#2B50EC", sortOrder: 0)
        let studioFolder = Folder(name: "Projects & Ideas", iconName: "lightbulb.fill", colorHex: "#C88A2E", sortOrder: 1)
        let planningFolder = Folder(name: "Daily Planning", iconName: "calendar", colorHex: "#2A8C6A", sortOrder: 2)
        folders = [studyFolder, studioFolder, planningFolder]

        let examTag = TagItem(name: "Exam Prep", colorHex: "#D14B3F")
        let lectureTag = TagItem(name: "Lecture", colorHex: "#2B50EC")
        let designTag = TagItem(name: "Architecture", colorHex: "#C88A2E")
        let focusTag = TagItem(name: "Active Recall", colorHex: "#2A8C6A")
        tags = [examTag, lectureTag, designTag, focusTag]

        // Welcome & Showcase Notebook
        let layer1 = InkLayer(name: "Ink Notes", isVisible: true, isLocked: false, opacity: 1.0, order: 0)
        let layer2 = InkLayer(name: "Annotations", isVisible: true, isLocked: false, opacity: 0.9, order: 1)
        var welcomePage1 = NotePage(
            index: 0,
            template: .cornell,
            paperTone: .warmAlabaster,
            layers: [layer1, layer2],
            textBoxes: [
                TextBoxItem(text: "Welcome to Vellum", x: 185, y: 58, width: 520, fontSize: 32, colorHex: "#1A1A1F", isBold: true, useSerif: true),
                TextBoxItem(text: "Archival Notes & Low-Latency Ink — zero subscriptions, 100% local-first.", x: 185, y: 108, width: 540, fontSize: 16, colorHex: "#61606B"),
                TextBoxItem(text: "CUE\nCOLUMN\n\nTap the Recall\nTape below to\npeek hidden\nanswers →", x: 34, y: 185, width: 125, fontSize: 13, colorHex: "#2B50EC", isBold: true),
                TextBoxItem(text: "Key Workflows:\n• Hold at the end of a stroke to snap crisp shapes & arrows\n• Switch brushes: Fountain, Fine Liner, Graphite, Calligraphy & Highlighter\n• Use the Drafting Ruler for degree-locked straight lines\n• Record lectures and tap any stroke to jump straight to that timestamp\n• Select handwriting with Lasso to OCR, Solve Math, or make Flashcards", x: 185, y: 185, width: 580, fontSize: 16, colorHex: "#1A1A1F"),
                TextBoxItem(text: "Active Recall Test:  Vellum uses SM-2 spaced repetition + on-device Vision OCR.", x: 185, y: 400, width: 560, fontSize: 16, colorHex: "#1A1A1F", backgroundHex: "#F5EEDB"),
                TextBoxItem(text: "Summary: Everything stays private in your device Files library — ready for eSign, SideStore, AltStore, and LiveContainer.", x: 34, y: 925, width: 740, fontSize: 14, colorHex: "#61606B", useSerif: true)
            ],
            stickers: [
                StickerItem(content: "VERIFIED ARCHIVE", isStamp: true, colorHex: "#2B50EC", x: 640, y: 96, scale: 0.95, rotationDegrees: -6)
            ],
            tapes: [
                TapeItem(x: 348, y: 394, width: 390, height: 34, colorHex: "#C88A2E", isRevealed: false, label: "Tap to reveal formula")
            ],
            comments: [
                CommentPin(text: "Tip: Open the Study Hub tab to review flashcards generated from your notes!", x: 745, y: 205)
            ],
            ocrText: "Welcome to Vellum Archival Notes Ink Cornell active recall spaced repetition OCR math solver audio sync PDF annotation",
            isBookmarked: true
        )
        welcomePage1.textBoxes[1].text = "Works with Apple Pencil AND ALL generic pencils (Baseus, Goojodoq, ESR, Adonit, passive & finger)."
        welcomePage1.strokes = [
            // Soft lemon highlight accent behind the title
            InkStroke(
                layerID: layer2.id,
                brush: .highlighter,
                colorHex: "#FDE047",
                width: 28,
                opacity: 0.36,
                points: [
                    StrokePoint(x: 185, y: 86, force: 0.7),
                    StrokePoint(x: 475, y: 86, force: 0.7)
                ]
            ),
            // Clean vector rounded diagram card + flow arrows demonstrating hold-to-snap shapes
            InkStroke(
                layerID: layer1.id,
                brush: .fountain,
                colorHex: "#2648E5",
                width: 2.6,
                opacity: 1.0,
                points: [],
                shape: RecognizedShape(kind: .roundedRectangle, startX: 190, startY: 500, endX: 350, endY: 580, filled: true)
            ),
            InkStroke(
                layerID: layer1.id,
                brush: .fountain,
                colorHex: "#2648E5",
                width: 2.6,
                opacity: 1.0,
                points: [],
                shape: RecognizedShape(kind: .arrow, startX: 356, startY: 540, endX: 432, endY: 540)
            ),
            InkStroke(
                layerID: layer1.id,
                brush: .fountain,
                colorHex: "#1F8A62",
                width: 2.6,
                opacity: 1.0,
                points: [],
                shape: RecognizedShape(kind: .ellipse, startX: 440, startY: 496, endX: 590, endY: 584, filled: true)
            ),
            InkStroke(
                layerID: layer1.id,
                brush: .fountain,
                colorHex: "#B87B22",
                width: 2.6,
                opacity: 1.0,
                points: [],
                shape: RecognizedShape(kind: .arrow, startX: 596, startY: 540, endX: 660, endY: 540)
            ),
            InkStroke(
                layerID: layer1.id,
                brush: .fountain,
                colorHex: "#B87B22",
                width: 2.6,
                opacity: 1.0,
                points: [],
                shape: RecognizedShape(kind: .diamond, startX: 666, startY: 492, endX: 760, endY: 588, filled: true)
            )
        ]
        welcomePage1.textBoxes.append(
            TextBoxItem(text: "Write / Sketch", x: 205, y: 525, width: 130, fontSize: 14, colorHex: "#2648E5", isBold: true, alignment: .center)
        )
        welcomePage1.textBoxes.append(
            TextBoxItem(text: "OCR + Sync", x: 455, y: 525, width: 120, fontSize: 14, colorHex: "#1F8A62", isBold: true, alignment: .center)
        )
        welcomePage1.textBoxes.append(
            TextBoxItem(text: "Recall", x: 678, y: 525, width: 70, fontSize: 13, colorHex: "#B87B22", isBold: true, alignment: .center)
        )

        let welcomePage2 = NotePage(
            index: 1,
            template: .gridEngineering,
            paperTone: .archivalCream,
            textBoxes: [
                TextBoxItem(text: "Physics & Math Sandbox", x: 56, y: 48, width: 620, fontSize: 28, colorHex: "#1A1A1F", isBold: true, useSerif: true),
                TextBoxItem(text: "Newton's Second Law: F = m · a\nKinetic Energy: KE = ½ m v²\nSample equation: 2x + 5 = 17  →  x = 6\n\nOpen the Calculator button in the top bar or circle any handwritten equation with Lasso to solve offline.", x: 56, y: 112, width: 640, fontSize: 17, colorHex: "#1A1A1F")
            ],
            ocrText: "Physics Math Sandbox Newton Second Law Kinetic Energy 2x + 5 = 17 x = 6"
        )

        let welcomeNB = Notebook(
            title: "Welcome to Vellum",
            subtitle: "Quick-Start Guide & Ink Studio",
            folderID: studyFolder.id,
            tagIDs: [lectureTag.id, focusTag.id],
            coverStyle: .midnightIndigo,
            defaultTemplate: .cornell,
            defaultPaperTone: .warmAlabaster,
            isFavorite: true,
            pages: [welcomePage1, welcomePage2]
        )

        let physicsPage = NotePage(
            index: 0,
            template: .cornell,
            paperTone: .pureWhite,
            textBoxes: [
                TextBoxItem(text: "Quantum & Classical Mechanics", x: 185, y: 58, width: 520, fontSize: 26, colorHex: "#1A1A1F", isBold: true, useSerif: true),
                TextBoxItem(text: "Entropy: A measure of disorder or the number of accessible microstates in a thermodynamic system.\n\nHeisenberg Uncertainty: It is impossible to simultaneously know both the exact position and exact momentum of a particle.\n\nWave-Particle Duality: Every quantum entity exhibits both wave-like and particle-like properties.", x: 185, y: 140, width: 575, fontSize: 16, colorHex: "#1A1A1F")
            ],
            tapes: [
                TapeItem(x: 182, y: 165, width: 320, height: 28, colorHex: "#2A8C6A", isRevealed: false, label: "Hide definition")
            ],
            ocrText: "Entropy disorder microstates Heisenberg Uncertainty position momentum Wave-Particle Duality quantum"
        )

        let physicsNB = Notebook(
            title: "Physics 204 — Lecture Notes",
            subtitle: "Fall Semester · Exam Prep",
            folderID: studyFolder.id,
            tagIDs: [examTag.id, lectureTag.id],
            coverStyle: .deepForest,
            defaultTemplate: .cornell,
            defaultPaperTone: .pureWhite,
            isFavorite: true,
            pages: [physicsPage]
        )

        let whiteboardPage = NotePage(
            index: 0,
            template: .dotted,
            paperTone: .midnight,
            isInfiniteCanvas: true,
            textBoxes: [
                TextBoxItem(text: "Product Architecture Whiteboard", x: 90, y: 80, width: 520, fontSize: 30, colorHex: "#F2EFE9", isBold: true, useSerif: true),
                TextBoxItem(text: "Infinite canvas for mind maps, flowcharts, and systems design.\nPan freely in any direction with two fingers or the Hand tool.", x: 90, y: 132, width: 560, fontSize: 16, colorHex: "#A0A1AD")
            ],
            ocrText: "Product Architecture Whiteboard mind maps flowcharts systems design"
        )

        let whiteboardNB = Notebook(
            title: "System Design Board",
            subtitle: "Infinite Canvas Whiteboard",
            folderID: studioFolder.id,
            tagIDs: [designTag.id],
            coverStyle: .obsidianGold,
            defaultTemplate: .dotted,
            defaultPaperTone: .midnight,
            orientation: .landscape,
            isWhiteboard: true,
            pages: [whiteboardPage]
        )

        let plannerPage = NotePage(
            index: 0,
            template: .weeklyPlanner,
            paperTone: .warmAlabaster,
            textBoxes: [
                TextBoxItem(text: "Week Goals: Finish Chapter 6 summary, review 20 flashcards, draft architecture diagram.", x: 48, y: 74, width: 710, fontSize: 14, colorHex: "#2B50EC", isBold: true)
            ],
            ocrText: "Week Goals Chapter 6 summary review flashcards architecture diagram"
        )

        let plannerNB = Notebook(
            title: "2027 Studio Planner",
            subtitle: "Weekly Focus & Habits",
            folderID: planningFolder.id,
            coverStyle: .brassParchment,
            defaultTemplate: .weeklyPlanner,
            defaultPaperTone: .warmAlabaster,
            pages: [plannerPage]
        )

        notebooks = [welcomeNB, physicsNB, whiteboardNB, plannerNB]

        let physicsDeck = FlashcardDeck(
            title: "Physics 204 Core Concepts",
            description: "Key laws, definitions, and exam formulas",
            colorHex: "#2A8C6A",
            iconName: "atom",
            notebookID: physicsNB.id
        )
        let designDeck = FlashcardDeck(
            title: "Vellum Shortcuts & Tips",
            description: "Master Apple Pencil & active recall workflows",
            colorHex: "#2B50EC",
            iconName: "pencil.and.outline",
            notebookID: welcomeNB.id
        )
        decks = [physicsDeck, designDeck]

        flashcards = [
            Flashcard(deckID: physicsDeck.id, front: "Define Entropy in thermodynamics", back: "A measure of disorder or the number of accessible microstates in a system (S = k ln Ω).", sourceNotebookID: physicsNB.id, sourcePageID: physicsPage.id),
            Flashcard(deckID: physicsDeck.id, front: "State the Heisenberg Uncertainty Principle", back: "You cannot simultaneously know both the exact position and exact momentum of a particle (Δx · Δp ≥ ħ/2).", sourceNotebookID: physicsNB.id, sourcePageID: physicsPage.id),
            Flashcard(deckID: physicsDeck.id, front: "What is Wave-Particle Duality?", back: "Every quantum entity displays both wave-like interference and particle-like discrete localization.", sourceNotebookID: physicsNB.id, sourcePageID: physicsPage.id),
            Flashcard(deckID: designDeck.id, front: "How do you snap a hand-drawn circle or arrow?", back: "Pause briefly (hold your stylus still for ~0.4s) at the end of any stroke to snap it cleanly.", sourceNotebookID: welcomeNB.id, sourcePageID: welcomePage1.id),
            Flashcard(deckID: designDeck.id, front: "How does Audio-Ink Sync work?", back: "Tap any stroke written during a lecture recording while Audio Seek mode is active to jump to that exact moment.", sourceNotebookID: welcomeNB.id, sourcePageID: welcomePage1.id)
        ]
    }
}
