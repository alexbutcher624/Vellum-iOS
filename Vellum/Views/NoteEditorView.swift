import SwiftUI
import UIKit
import PhotosUI

/// Full-bleed writing & study workspace uniting low-latency ink, templates, layers,
/// audio-ink sync, text boxes, stickers, hyperlinks, recall tape, ruler, zoom window,
/// lasso AI/OCR/Math bar, side-by-side split view, and presentation laser mode.
struct NoteEditorView: View {
    @ObservedObject var store: StorageManager
    @ObservedObject var settings: AppSettings
    @StateObject private var audioService = AudioSyncService()

    @State var notebook: Notebook
    @State private var currentPageIndex: Int = 0
    @State private var toolState = CanvasToolState()
    @State private var rulerState = RulerState()
    @State private var showZoomWindow = false
    @State private var zoomScale: CGFloat = 1.0
    @State private var panOffset: CGSize = .zero

    // Undo / Redo Stacks per session
    @State private var undoStack: [NotePage] = []
    @State private var redoStack: [NotePage] = []

    // Panels & Sheets
    @State private var showLayersPanel = false
    @State private var showPagesPanel = false
    @State private var showStickersSheet = false
    @State private var showAudioDrawer = false
    @State private var showCalculator = false
    @State private var showAIAssistant = false
    @State private var showExportSheet = false
    @State private var showHyperlinkPicker = false
    @State private var isPresentationMode = false
    @State private var showSplitReference = false
    @State private var referenceNotebookID: UUID?
    @State private var showTemplateMenu = false
    @State private var selectedPhotoItem: PhotosPickerItem?

    // Lasso Selection Bar
    @State private var lassoStrokes: [InkStroke] = []
    @State private var showLassoBar = false
    @State private var lassoOCRToast: String?

    // Text Box Editing
    @State private var editingTextBoxID: UUID?
    @State private var showAddComment = false
    @State private var newCommentText = ""
    @State private var showRenameAlert = false
    @State private var renameDraft = ""

    var onJumpToNotebook: (UUID, UUID?) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var sizeClass

    private var isCompact: Bool { sizeClass == .compact }

    private var safePageIndex: Int {
        max(0, min(currentPageIndex, max(0, notebook.pages.count - 1)))
    }

    private var currentPageBinding: Binding<NotePage> {
        Binding(
            get: { notebook.pages[safePageIndex] },
            set: { updated in
                notebook.pages[safePageIndex] = updated
            }
        )
    }

    var body: some View {
        let page = notebook.pages[safePageIndex]
        let logicalSize = page.isInfiniteCanvas
            ? CGSize(width: 1600, height: 1200)
            : notebook.orientation.logicalSize

        ZStack {
            VellumTheme.appBackground.ignoresSafeArea()

            HStack(spacing: 0) {
                // Main Canvas Area
                VStack(spacing: 0) {
                    // Floating Toolbar (hidden in Presentation Mode)
                    if !isPresentationMode {
                        FloatingToolbarView(
                            toolState: $toolState,
                            showRuler: $rulerState.isVisible,
                            showZoomWindow: $showZoomWindow,
                            settings: settings,
                            canUndo: !undoStack.isEmpty,
                            canRedo: !redoStack.isEmpty,
                            isCompact: isCompact,
                            onUndo: performUndo,
                            onRedo: performRedo,
                            onOpenStickers: { showStickersSheet = true }
                        )
                        .padding(.horizontal, isCompact ? 8 : 16)
                        .padding(.top, 6)
                        .padding(.bottom, 6)
                    }

                    // Active Audio Sync Capsule
                    if showAudioDrawer {
                        AudioDrawerView(
                            notebook: $notebook,
                            audioService: audioService,
                            onCommit: saveNotebook,
                            onClose: { withAnimation { showAudioDrawer = false } }
                        )
                        .padding(.horizontal, 14)
                        .padding(.bottom, 8)
                        .transition(.move(edge: .top).combined(with: .opacity))
                    }

                    // Lasso Quick-Action Strip
                    if showLassoBar && !lassoStrokes.isEmpty {
                        lassoActionBar
                            .padding(.bottom, 6)
                            .transition(.scale.combined(with: .opacity))
                    }

                    if let toast = lassoOCRToast {
                        Text(toast)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(VellumTheme.inkPrimary.opacity(0.92), in: Capsule())
                            .padding(.bottom, 4)
                    }

                    // Main Paper / Whiteboard Viewport
                    GeometryReader { geo in
                        let fitScale = min((geo.size.width - (isCompact ? 12 : 36)) / logicalSize.width, 1.15)
                        let displayScale = max(0.35, min(3.5, fitScale * zoomScale))

                        ScrollView([.horizontal, .vertical], showsIndicators: false) {
                            ZStack(alignment: .topLeading) {
                                // Low-Latency Ink Canvas + Vector Paper Template
                                VellumCanvasView(
                                    page: currentPageBinding,
                                    pageSize: logicalSize,
                                    toolState: activeToolStateSnapshot(),
                                    rulerState: rulerState,
                                    pdfBackgroundImage: pdfImage(for: page),
                                    onCommitChange: { updated, _ in
                                        pushUndoSnapshot(page)
                                        notebook.pages[safePageIndex] = updated
                                        saveNotebook()
                                    },
                                    onSeekAudio: { recID, ts in
                                        if let rec = notebook.recordings.first(where: { $0.id == recID }) {
                                            withAnimation { showAudioDrawer = true }
                                            audioService.play(recording: rec, from: ts)
                                        }
                                    },
                                    onLassoActionReady: { selected, _ in
                                        lassoStrokes = selected
                                        withAnimation(.spring(response: 0.25)) { showLassoBar = true }
                                    },
                                    onPencilDoubleTap: handlePencilDoubleTap,
                                    onPencilSqueeze: handlePencilSqueeze,
                                    onUndoGesture: performUndo,
                                    onRedoGesture: performRedo
                                )
                                .frame(width: logicalSize.width, height: logicalSize.height)

                                // Embedded Images Overlay
                                ForEach(Array(page.images.enumerated()), id: \.element.id) { idx, imgItem in
                                    if let uiImg = PDFDocumentService.shared.loadImage(filename: imgItem.filename) {
                                        Image(uiImage: uiImg)
                                            .resizable()
                                            .scaledToFit()
                                            .frame(width: imgItem.width, height: imgItem.height)
                                            .position(x: imgItem.x + imgItem.width / 2, y: imgItem.y + imgItem.height / 2)
                                            .gesture(
                                                DragGesture().onChanged { val in
                                                    notebook.pages[safePageIndex].images[idx].x = val.location.x - imgItem.width / 2
                                                    notebook.pages[safePageIndex].images[idx].y = val.location.y - imgItem.height / 2
                                                }.onEnded { _ in saveNotebook() }
                                            )
                                    }
                                }

                                // Rich Typed Text Boxes
                                ForEach(Array(page.textBoxes.enumerated()), id: \.element.id) { idx, box in
                                    textBoxOverlay(index: idx, box: box)
                                }

                                // Stickers & Stamps
                                ForEach(Array(page.stickers.enumerated()), id: \.element.id) { idx, sticker in
                                    stickerOverlay(index: idx, sticker: sticker)
                                }

                                // Hyperlink Badges
                                ForEach(page.links) { link in
                                    Button {
                                        onJumpToNotebook(link.targetNotebookID, link.targetPageID)
                                    } label: {
                                        Label(link.label, systemImage: "link")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 5)
                                            .background(VellumTheme.sapphire, in: Capsule())
                                    }
                                    .position(x: link.x, y: link.y)
                                }

                                // Comment Pins
                                ForEach(Array(page.comments.enumerated()), id: \.element.id) { idx, comment in
                                    Menu {
                                        Text(comment.text)
                                        Button("Resolve / Delete", role: .destructive) {
                                            notebook.pages[safePageIndex].comments.remove(at: idx)
                                            saveNotebook()
                                        }
                                    } label: {
                                        Image(systemName: "bubble.left.fill")
                                            .font(.system(size: 16))
                                            .foregroundStyle(VellumTheme.brass)
                                            .padding(6)
                                            .background(.ultraThinMaterial, in: Circle())
                                    }
                                    .position(x: comment.x, y: comment.y)
                                }

                                // Drafting Ruler Overlay
                                RulerOverlayView(state: $rulerState, useMetric: settings.rulerUsesMetric)

                                // Tap-to-place Text Box catcher when in Text tool mode
                                if toolState.tool == .textBox {
                                    Color.clear
                                        .contentShape(Rectangle())
                                        .onTapGesture { loc in
                                            let newBox = TextBoxItem(
                                                text: "New note…",
                                                x: max(20, loc.x - 10),
                                                y: max(20, loc.y - 10),
                                                width: 280,
                                                fontSize: 17,
                                                colorHex: page.paperTone.defaultInkHex
                                            )
                                            notebook.pages[safePageIndex].textBoxes.append(newBox)
                                            editingTextBoxID = newBox.id
                                            toolState.tool = .pan
                                            saveNotebook()
                                        }
                                }
                            }
                            .background(Color(hexString: page.paperTone.backgroundHex))
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                            .shadow(color: Color.black.opacity(0.14), radius: 18, x: 0, y: 8)
                            .scaleEffect(displayScale, anchor: .topLeading)
                            .frame(
                                width: logicalSize.width * displayScale + (isCompact ? 16 : 48),
                                height: logicalSize.height * displayScale + (isCompact ? 16 : 48),
                                alignment: .center
                            )
                        }
                        .simultaneousGesture(
                            MagnificationGesture()
                                .onChanged { val in
                                    zoomScale = max(0.5, min(3.0, val))
                                }
                        )
                    }

                    // Bottom Bar: Page Navigation + Reveal Tape Quick Controls + Zoom Reset
                    if !isPresentationMode {
                        bottomStatusBar
                    }
                }

                // Side-by-Side Split View Reference Pane (iPad / wide screens)
                if showSplitReference && !isCompact {
                    Divider()
                    splitReferencePane
                        .frame(width: 380)
                }
            }

            // Presentation Mode Exit Pill
            if isPresentationMode {
                VStack {
                    Spacer()
                    HStack(spacing: 14) {
                        Image(systemName: "dot.radiowaves.left.and.right")
                            .foregroundStyle(VellumTheme.vermilion)
                        Text("Presentation Mode · Laser Active")
                            .font(.caption.weight(.semibold))
                        Button("Exit") {
                            isPresentationMode = false
                            toolState.tool = .pen
                        }
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(VellumTheme.sapphire, in: Capsule())
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .vellumGlassPill(cornerRadius: 24)
                    .padding(.bottom, 22)
                }
            }
        }
        .navigationTitle(notebook.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                if !isCompact {
                    Button {
                        withAnimation { showAudioDrawer.toggle() }
                    } label: {
                        Image(systemName: audioService.isRecording ? "waveform.circle.fill" : "mic")
                            .foregroundStyle(audioService.isRecording ? VellumTheme.vermilion : VellumTheme.inkPrimary)
                    }
                    .help("Audio Recording Sync")

                    Button {
                        showLayersPanel = true
                    } label: {
                        Image(systemName: "square.3.layers.3d")
                    }
                    .help("Layers")

                    Button {
                        showPagesPanel = true
                    } label: {
                        Image(systemName: "rectangle.grid.2x2")
                    }
                    .help("Pages Organizer")

                    Button {
                        showCalculator = true
                    } label: {
                        Image(systemName: "function")
                    }
                    .help("Math Solver")

                    Button {
                        showAIAssistant = true
                    } label: {
                        Image(systemName: "sparkles")
                            .foregroundStyle(VellumTheme.brass)
                    }
                    .help("Study AI Assistant")

                    Button {
                        withAnimation { showSplitReference.toggle() }
                    } label: {
                        Image(systemName: showSplitReference ? "rectangle.split.2x1.fill" : "rectangle.split.2x1")
                    }
                    .help("Split Reference View")
                }

                Menu {
                    Button { showPagesPanel = true } label: { Label("Pages Organizer", systemImage: "rectangle.grid.2x2") }
                    Button { showLayersPanel = true } label: { Label("Layers", systemImage: "square.3.layers.3d") }
                    Button { showAudioDrawer.toggle() } label: { Label("Audio Studio", systemImage: "mic") }
                    Button { showCalculator = true } label: { Label("Math Solver", systemImage: "function") }
                    Button { showAIAssistant = true } label: { Label("Study AI Assistant", systemImage: "sparkles") }
                    Divider()
                    Button { showTemplateMenu = true } label: { Label("Change Paper Template", systemImage: "doc.plaintext") }
                    Button { showHyperlinkPicker = true } label: { Label("Insert Hyperlink", systemImage: "link") }
                    Button { showAddComment = true } label: { Label("Add Comment Pin", systemImage: "bubble.left.and.text.bubble.right") }
                    PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                        Label("Insert Photo", systemImage: "photo.on.rectangle")
                    }
                    Divider()
                    Button {
                        isPresentationMode = true
                        toolState.tool = .laser
                    } label: {
                        Label("Presentation Laser Mode", systemImage: "dot.radiowaves.left.and.right")
                    }
                    Button {
                        renameDraft = notebook.title
                        showRenameAlert = true
                    } label: {
                        Label("Rename Notebook", systemImage: "pencil")
                    }
                    Button {
                        showExportSheet = true
                    } label: {
                        Label("Export & Share (PDF / PNG)", systemImage: "square.and.arrow.up")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .onAppear {
            store.markOpened(notebook.id)
            toolState.activeLayerID = notebook.pages[safePageIndex].layers.first?.id
            toolState.stabilization = settings.defaultStabilization
            toolState.pencilOnly = settings.pencilOnlyMode
            toolState.autoShapeRecognition = settings.autoShapeRecognition
            toolState.shapeHoldDuration = settings.shapeHoldDuration
            toolState.colorHex = notebook.pages[safePageIndex].paperTone.isDark ? "#F2EFE9" : "#2B50EC"
        }
        .onChange(of: selectedPhotoItem) { newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self),
                   let img = UIImage(data: data),
                   let filename = PDFDocumentService.shared.saveImportedImage(img) {
                    let ratio = img.size.height / max(1, img.size.width)
                    let width: CGFloat = 280
                    let item = EmbeddedImageItem(filename: filename, x: 180, y: 200, width: width, height: width * ratio)
                    notebook.pages[safePageIndex].images.append(item)
                    saveNotebook()
                }
                selectedPhotoItem = nil
            }
        }
        .onDisappear {
            saveNotebook()
        }
        .sheet(isPresented: $showLayersPanel) {
            LayersPanelView(page: currentPageBinding, activeLayerID: $toolState.activeLayerID, onCommit: saveNotebook)
        }
        .sheet(isPresented: $showPagesPanel) {
            PagesOrganizerView(notebook: $notebook, currentPageIndex: $currentPageIndex, onCommit: saveNotebook)
        }
        .sheet(isPresented: $showStickersSheet) {
            StickersPickerView { content, isStamp, colorHex in
                let item = StickerItem(content: content, isStamp: isStamp, colorHex: colorHex, x: 320, y: 260)
                notebook.pages[safePageIndex].stickers.append(item)
                saveNotebook()
                VellumTheme.lightImpact()
            }
        }
        .sheet(isPresented: $showCalculator) {
            CalculatorToolSheet { resultLine in
                let box = TextBoxItem(text: resultLine, x: 120, y: 220, width: 320, fontSize: 17, colorHex: "#2A8C6A", backgroundHex: "#EFF4F0", isBold: true)
                notebook.pages[safePageIndex].textBoxes.append(box)
                saveNotebook()
            }
        }
        .sheet(isPresented: $showAIAssistant) {
            AIAssistantSheet(
                sourceText: notebook.combinedSearchableText,
                notebookTitle: notebook.title,
                notebookID: notebook.id,
                pageID: notebook.pages[safePageIndex].id,
                store: store,
                settings: settings
            ) { generated in
                let box = TextBoxItem(text: generated, x: 80, y: 180, width: 420, fontSize: 15, colorHex: page.paperTone.defaultInkHex, backgroundHex: page.paperTone.isDark ? "#23262D" : "#F7F5F0")
                notebook.pages[safePageIndex].textBoxes.append(box)
                saveNotebook()
            }
        }
        .sheet(isPresented: $showExportSheet) {
            ExportNotebookSheet(notebook: notebook, currentPageIndex: safePageIndex)
        }
        .sheet(isPresented: $showHyperlinkPicker) {
            HyperlinkPickerView(store: store) { label, targetNB, targetPage in
                let link = PageLinkItem(label: label, targetNotebookID: targetNB, targetPageID: targetPage, x: 240, y: 160)
                notebook.pages[safePageIndex].links.append(link)
                saveNotebook()
            }
        }
        .sheet(isPresented: $showTemplateMenu) {
            templateSwapSheet
        }
        .alert("Add Comment Pin", isPresented: $showAddComment) {
            TextField("Your note or question", text: $newCommentText)
            Button("Add") {
                if !newCommentText.trimmingCharacters(in: .whitespaces).isEmpty {
                    let pin = CommentPin(text: newCommentText, x: 640, y: 220)
                    notebook.pages[safePageIndex].comments.append(pin)
                    saveNotebook()
                }
                newCommentText = ""
            }
            Button("Cancel", role: .cancel) { newCommentText = "" }
        }
        .alert("Rename Notebook", isPresented: $showRenameAlert) {
            TextField("Title", text: $renameDraft)
            Button("Save") {
                if !renameDraft.trimmingCharacters(in: .whitespaces).isEmpty {
                    notebook.title = renameDraft.trimmingCharacters(in: .whitespaces)
                    saveNotebook()
                }
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    // MARK: - Subviews

    private var lassoActionBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Text("\(lassoStrokes.count) selected")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(VellumTheme.sapphire)

                Button("OCR → Text") {
                    Task {
                        let txt = await HandwritingOCRService.shared.recognizeText(from: lassoStrokes, pageSize: notebook.orientation.logicalSize)
                        if !txt.isEmpty {
                            let box = TextBoxItem(text: txt, x: 140, y: 180, width: 320, fontSize: 16, colorHex: notebook.pages[safePageIndex].paperTone.defaultInkHex)
                            notebook.pages[safePageIndex].textBoxes.append(box)
                            notebook.pages[safePageIndex].ocrText += "\n" + txt
                            saveNotebook()
                            showToast("Converted to text!")
                        } else {
                            showToast("No readable text detected")
                        }
                    }
                }
                .buttonStyle(.bordered)

                Button("Solve Math") {
                    Task {
                        let txt = await HandwritingOCRService.shared.recognizeText(from: lassoStrokes, pageSize: notebook.orientation.logicalSize)
                        let eval = MathEngine.solve(txt)
                        let box = TextBoxItem(text: "= \(eval.resultText)", x: 240, y: 240, width: 220, fontSize: 18, colorHex: "#2A8C6A", isBold: true)
                        notebook.pages[safePageIndex].textBoxes.append(box)
                        saveNotebook()
                        showToast("\(eval.expression) → \(eval.resultText)")
                    }
                }
                .buttonStyle(.bordered)

                Button("Duplicate") {
                    let copies = lassoStrokes.map { s -> InkStroke in
                        var c = s.translated(dx: 24, dy: 24)
                        c.id = UUID()
                        return c
                    }
                    notebook.pages[safePageIndex].strokes.append(contentsOf: copies)
                    saveNotebook()
                }
                .buttonStyle(.bordered)

                ForEach(["#2B50EC", "#9B2C2C", "#2A8C6A", "#1A1A1F"], id: \.self) { hex in
                    Circle()
                        .fill(Color(hexString: hex))
                        .frame(width: 20, height: 20)
                        .onTapGesture {
                            let ids = Set(lassoStrokes.map(\.id))
                            for i in notebook.pages[safePageIndex].strokes.indices where ids.contains(notebook.pages[safePageIndex].strokes[i].id) {
                                notebook.pages[safePageIndex].strokes[i].colorHex = hex
                            }
                            saveNotebook()
                        }
                }

                Button(role: .destructive) {
                    let ids = Set(lassoStrokes.map(\.id))
                    notebook.pages[safePageIndex].strokes.removeAll { ids.contains($0.id) }
                    lassoStrokes = []
                    showLassoBar = false
                    saveNotebook()
                } label: {
                    Image(systemName: "trash")
                }
                .buttonStyle(.bordered)

                Button("Done") {
                    lassoStrokes = []
                    showLassoBar = false
                }
                .font(.caption.weight(.semibold))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
        }
        .vellumGlassPill(cornerRadius: 18)
        .padding(.horizontal, 12)
    }

    private func textBoxOverlay(index: Int, box: TextBoxItem) -> some View {
        let isEditing = editingTextBoxID == box.id
        return Group {
            if isEditing {
                TextEditor(text: Binding(
                    get: { notebook.pages[safePageIndex].textBoxes[index].text },
                    set: { notebook.pages[safePageIndex].textBoxes[index].text = $0 }
                ))
                .font(box.useSerif ? VellumTheme.serifTitle(box.fontSize, weight: box.isBold ? .bold : .regular) : .system(size: box.fontSize, weight: box.isBold ? .bold : .regular))
                .foregroundStyle(Color(hexString: box.colorHex))
                .frame(width: box.width)
                .frame(minHeight: 48)
                .scrollContentBackground(.hidden)
                .padding(4)
                .background(Color.white.opacity(0.92), in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(VellumTheme.sapphire, lineWidth: 1.5))
                .position(x: box.x + box.width / 2, y: box.y + 30)
                .onSubmit {
                    editingTextBoxID = nil
                    saveNotebook()
                }
            } else {
                Text(box.text)
                    .font(box.useSerif ? VellumTheme.serifTitle(box.fontSize, weight: box.isBold ? .bold : .regular) : .system(size: box.fontSize, weight: box.isBold ? .bold : .regular))
                    .foregroundStyle(Color(hexString: box.colorHex))
                    .padding(.horizontal, box.backgroundHex != nil ? 8 : 2)
                    .padding(.vertical, box.backgroundHex != nil ? 4 : 1)
                    .background(
                        Group {
                            if let bg = box.backgroundHex {
                                RoundedRectangle(cornerRadius: 6).fill(Color(hexString: bg).opacity(0.9))
                            }
                        }
                    )
                    .frame(width: box.width, alignment: .leading)
                    .position(x: box.x + box.width / 2, y: box.y + 20)
                    .onTapGesture(count: 2) {
                        editingTextBoxID = box.id
                    }
                    .contextMenu {
                        Button("Edit Text") { editingTextBoxID = box.id }
                        Button("Make Serif / Sans") {
                            notebook.pages[safePageIndex].textBoxes[index].useSerif.toggle()
                            saveNotebook()
                        }
                        Button("Delete", role: .destructive) {
                            notebook.pages[safePageIndex].textBoxes.remove(at: index)
                            saveNotebook()
                        }
                    }
            }
        }
    }

    private func stickerOverlay(index: Int, sticker: StickerItem) -> some View {
        Group {
            if sticker.isStamp {
                Text(sticker.content)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Color(hexString: sticker.colorHex))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color(hexString: sticker.colorHex), lineWidth: 2))
            } else {
                Text(sticker.content)
                    .font(.system(size: 42))
            }
        }
        .scaleEffect(sticker.scale)
        .rotationEffect(.degrees(sticker.rotationDegrees))
        .position(x: sticker.x, y: sticker.y)
        .gesture(
            DragGesture().onChanged { val in
                notebook.pages[safePageIndex].stickers[index].x = val.location.x
                notebook.pages[safePageIndex].stickers[index].y = val.location.y
            }.onEnded { _ in saveNotebook() }
        )
        .contextMenu {
            Button("Delete", role: .destructive) {
                notebook.pages[safePageIndex].stickers.remove(at: index)
                saveNotebook()
            }
        }
    }

    private var bottomStatusBar: some View {
        HStack(spacing: 14) {
            Button {
                if safePageIndex > 0 { currentPageIndex = safePageIndex - 1 }
            } label: {
                Image(systemName: "chevron.left")
            }
            .disabled(safePageIndex == 0)

            Button {
                showPagesPanel = true
            } label: {
                Text("Page \(safePageIndex + 1) / \(notebook.pages.count)")
                    .font(VellumTheme.mono(12, weight: .semibold))
                    .foregroundStyle(VellumTheme.inkPrimary)
            }

            Button {
                if safePageIndex < notebook.pages.count - 1 {
                    currentPageIndex = safePageIndex + 1
                } else {
                    let newPage = NotePage(
                        index: notebook.pages.count,
                        template: notebook.defaultTemplate,
                        paperTone: notebook.defaultPaperTone,
                        isInfiniteCanvas: notebook.isWhiteboard
                    )
                    notebook.pages.append(newPage)
                    currentPageIndex = notebook.pages.count - 1
                    saveNotebook()
                }
            } label: {
                Image(systemName: safePageIndex < notebook.pages.count - 1 ? "chevron.right" : "plus.circle.fill")
                    .foregroundStyle(safePageIndex < notebook.pages.count - 1 ? VellumTheme.inkPrimary : VellumTheme.sapphire)
            }

            Spacer()

            // Quick Reveal/Hide All Recall Tape when tapes exist on page
            if !notebook.pages[safePageIndex].tapes.isEmpty {
                let anyHidden = notebook.pages[safePageIndex].tapes.contains { !$0.isRevealed }
                Button {
                    for i in notebook.pages[safePageIndex].tapes.indices {
                        notebook.pages[safePageIndex].tapes[i].isRevealed = anyHidden
                    }
                    saveNotebook()
                } label: {
                    Label(anyHidden ? "Reveal All" : "Hide All", systemImage: anyHidden ? "eye" : "eye.slash")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(VellumTheme.brass)
                }
            }

            Button {
                withAnimation(.spring(response: 0.28)) { zoomScale = 1.0 }
            } label: {
                Text("\(Int(zoomScale * 100))%")
                    .font(VellumTheme.mono(11))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 9)
        .background(.ultraThinMaterial)
    }

    private var splitReferencePane: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Reference Note")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    withAnimation { showSplitReference = false }
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
            }
            Picker("Reference", selection: $referenceNotebookID) {
                Text("Pick a note…").tag(UUID?.none)
                ForEach(store.notebooks.filter { $0.id != notebook.id }) { nb in
                    Text(nb.title).tag(UUID?.some(nb.id))
                }
            }
            .pickerStyle(.menu)

            if let refID = referenceNotebookID,
               let refNB = store.notebooks.first(where: { $0.id == refID }) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(refNB.title)
                            .font(VellumTheme.serifTitle(20))
                        ForEach(refNB.pages) { p in
                            VStack(alignment: .leading, spacing: 6) {
                                Text("PAGE \(p.index + 1)")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(VellumTheme.sapphire)
                                ForEach(p.textBoxes) { tb in
                                    Text(tb.text).font(.subheadline)
                                }
                                if !p.ocrText.isEmpty {
                                    Text(p.ocrText).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .vellumCard(cornerRadius: 12)
                        }
                    }
                }
            } else {
                Text("Select another notebook to read side-by-side while taking notes.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
            }
        }
        .padding(14)
        .background(VellumTheme.surfaceElevated)
    }

    private var templateSwapSheet: some View {
        NavigationStack {
            List {
                Section("Paper Tone") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(PaperTone.allCases) { tone in
                                Button {
                                    notebook.pages[safePageIndex].paperTone = tone
                                    saveNotebook()
                                } label: {
                                    VStack(spacing: 4) {
                                        RoundedRectangle(cornerRadius: 8)
                                            .fill(Color(hexString: tone.backgroundHex))
                                            .frame(width: 44, height: 32)
                                            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(notebook.pages[safePageIndex].paperTone == tone ? VellumTheme.sapphire : Color.gray.opacity(0.4), lineWidth: 2))
                                        Text(tone.displayName).font(.caption2)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                Section("Template") {
                    ForEach(PaperTemplate.allCases) { tmpl in
                        Button {
                            notebook.pages[safePageIndex].template = tmpl
                            saveNotebook()
                            showTemplateMenu = false
                        } label: {
                            HStack {
                                Label(tmpl.displayName, systemImage: tmpl.systemIcon)
                                Spacer()
                                if notebook.pages[safePageIndex].template == tmpl {
                                    Image(systemName: "checkmark").foregroundStyle(VellumTheme.sapphire)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Page Style")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { showTemplateMenu = false }
                }
            }
        }
    }

    // MARK: - Helpers

    private func activeToolStateSnapshot() -> CanvasToolState {
        var copy = toolState
        copy.pencilOnly = settings.pencilOnlyMode
        copy.autoShapeRecognition = settings.autoShapeRecognition
        copy.shapeHoldDuration = settings.shapeHoldDuration
        if audioService.isRecording {
            copy.activeRecordingID = audioService.activeRecordingID
            copy.activeRecordingTime = audioService.currentTime
        }
        if audioService.isPlaying {
            copy.highlightedAudioTime = audioService.currentTime
        }
        return copy
    }

    private func pdfImage(for page: NotePage) -> UIImage? {
        guard let filename = page.pdfFilename, let idx = page.pdfPageIndex else { return nil }
        return PDFDocumentService.shared.renderPDFPage(filename: filename, pageIndex: idx, targetSize: notebook.orientation.logicalSize)
    }

    private func pushUndoSnapshot(_ oldPage: NotePage) {
        undoStack.append(oldPage)
        if undoStack.count > 60 { undoStack.removeFirst() }
        redoStack.removeAll()
    }

    private func performUndo() {
        guard let prev = undoStack.popLast() else { return }
        redoStack.append(notebook.pages[safePageIndex])
        notebook.pages[safePageIndex] = prev
        saveNotebook()
        VellumTheme.selectionHaptic()
    }

    private func performRedo() {
        guard let next = redoStack.popLast() else { return }
        undoStack.append(notebook.pages[safePageIndex])
        notebook.pages[safePageIndex] = next
        saveNotebook()
        VellumTheme.selectionHaptic()
    }

    private func handlePencilDoubleTap() {
        applyPencilAction(settings.doubleTapAction)
    }

    private func handlePencilSqueeze() {
        applyPencilAction(settings.squeezeAction)
    }

    private func applyPencilAction(_ action: SqueezeAction) {
        switch action {
        case .toggleEraser:
            toolState.tool = toolState.tool == .eraser ? .pen : .eraser
        case .cycleFavorites:
            guard !settings.favoritePens.isEmpty else { return }
            let next = settings.favoritePens.first(where: { $0.colorHex != toolState.colorHex || $0.brush != toolState.brush }) ?? settings.favoritePens[0]
            toolState.brush = next.brush
            toolState.colorHex = next.colorHex
            toolState.width = next.width
            toolState.tool = next.brush.isHighlighter ? .highlighter : .pen
        case .togglePalette:
            toolState.tool = .pen
        case .undo:
            performUndo()
        }
        VellumTheme.selectionHaptic()
    }

    private func saveNotebook() {
        store.updateNotebook(notebook)
    }

    private func showToast(_ msg: String) {
        lassoOCRToast = msg
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) {
            if lassoOCRToast == msg { lassoOCRToast = nil }
        }
    }
}
