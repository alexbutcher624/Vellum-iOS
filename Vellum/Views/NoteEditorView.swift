import SwiftUI
import UIKit
import PhotosUI

/// Vellum 2.0 full-bleed pro writing workspace uniting:
/// - Native UIScrollView pinch-zoom & 2-finger pan canvas (works with ALL generic pencils!)
/// - Two-tier studio toolbar + collapsible page thumbnail sidebar
/// - Working Zoom Window writing strip
/// - Draggable, resizable, rich-formatted text boxes, stickers, stamps, images, hyperlinks & comments
/// - Audio-ink sync studio + compact live mini-player pill
/// - Lasso AI / OCR / Math / Flashcard action bar
/// - Side-by-side split reference view & presentation laser mode
struct NoteEditorView: View {
    @ObservedObject var store: StorageManager
    @ObservedObject var settings: AppSettings
    @StateObject private var audioService = AudioSyncService()

    @State var notebook: Notebook
    var initialPageID: UUID? = nil
    @State private var currentPageIndex: Int = 0
    @State private var toolState = CanvasToolState()
    @State private var rulerState = RulerState()
    @State private var showZoomWindow = false
    @State private var showThumbnailStrip = false
    @State private var currentZoomScale: CGFloat = 1.0
    @State private var requestedZoomScale: CGFloat? = nil

    // Undo / Redo Stacks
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

    // Lasso Bar
    @State private var lassoStrokes: [InkStroke] = []
    @State private var showLassoBar = false
    @State private var toastMessage: String?

    // Interactive Object Selection
    @State private var selectedTextBoxID: UUID?
    @State private var editingTextBoxID: UUID?
    @State private var showAddComment = false
    @State private var newCommentText = ""
    @State private var showRenameAlert = false
    @State private var renameDraft = ""

    var onJumpToNotebook: (UUID, UUID?) -> Void
    @Environment(\.horizontalSizeClass) private var sizeClass
    private var isCompact: Bool { sizeClass == .compact }

    private var safePageIndex: Int {
        max(0, min(currentPageIndex, max(0, notebook.pages.count - 1)))
    }

    private var currentPageBinding: Binding<NotePage> {
        Binding(
            get: { notebook.pages[safePageIndex] },
            set: { notebook.pages[safePageIndex] = $0 }
        )
    }

    var body: some View {
        let page = notebook.pages[safePageIndex]
        let logicalSize = page.isInfiniteCanvas
            ? CGSize(width: 1600, height: 1200)
            : notebook.orientation.logicalSize
        let anyTapeHidden = page.tapes.contains { !$0.isRevealed }

        ZStack {
            VellumTheme.deskSurface.ignoresSafeArea()

            HStack(spacing: 0) {
                // Collapsible Left Page Thumbnail Filmstrip (like GoodNotes / Notability)
                if showThumbnailStrip && !isPresentationMode && !isCompact {
                    thumbnailStrip
                        .frame(width: 132)
                    Divider()
                }

                // Main Editor Column
                VStack(spacing: 0) {
                    // Top Toolbar Dock
                    if !isPresentationMode && settings.toolbarDockPosition == .top {
                        FloatingToolbarView(
                            toolState: $toolState,
                            showRuler: $rulerState.isVisible,
                            showZoomWindow: $showZoomWindow,
                            settings: settings,
                            canUndo: !undoStack.isEmpty,
                            canRedo: !redoStack.isEmpty,
                            isCompact: isCompact,
                            tapeCount: page.tapes.count,
                            anyTapeHidden: anyTapeHidden,
                            onToggleAllTapes: toggleAllTapes,
                            onUndo: performUndo,
                            onRedo: performRedo,
                            onOpenStickers: { showStickersSheet = true }
                        )
                        .padding(.horizontal, isCompact ? 8 : 16)
                        .padding(.top, 6)
                        .padding(.bottom, 6)
                    }

                    // Compact Audio Live Status Pill (when recording/playing and drawer closed)
                    if (audioService.isRecording || audioService.isPlaying) && !showAudioDrawer {
                        audioMiniPill
                            .padding(.bottom, 4)
                    }

                    // Full Audio Studio Drawer
                    if showAudioDrawer {
                        AudioDrawerView(
                            notebook: $notebook,
                            audioService: audioService,
                            onCommit: saveNotebook,
                            onClose: { withAnimation(VellumTheme.quickSpring) { showAudioDrawer = false } }
                        )
                        .padding(.horizontal, 14)
                        .padding(.bottom, 6)
                        .transition(.move(edge: .top).combined(with: .opacity))
                    }

                    // Rich Text Box Formatting Bar (visible when a text box is selected/editing)
                    if let tbID = editingTextBoxID ?? selectedTextBoxID,
                       let tbIdx = page.textBoxes.firstIndex(where: { $0.id == tbID }) {
                        textFormattingBar(index: tbIdx)
                            .padding(.bottom, 6)
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }

                    // Lasso Quick-Action Strip
                    if showLassoBar && !lassoStrokes.isEmpty {
                        lassoActionBar
                            .padding(.bottom, 6)
                            .transition(.scale.combined(with: .opacity))
                    }

                    // Toast Feedback
                    if let toast = toastMessage {
                        Text(toast)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(VellumTheme.sapphire.opacity(0.95), in: Capsule())
                            .shadow(radius: 8)
                            .padding(.bottom, 4)
                    }

                    // Native UIScrollView Dual-Layer Canvas (Butter-smooth Zoom & Generic Stylus!)
                    VellumCanvasScrollView(
                        page: currentPageBinding,
                        pageSize: logicalSize,
                        toolState: activeToolStateSnapshot(),
                        rulerState: rulerState,
                        pdfBackgroundImage: pdfImage(for: page),
                        currentZoomScale: $currentZoomScale,
                        requestedZoomScale: requestedZoomScale,
                        onZoomRequestHandled: { requestedZoomScale = nil },
                        onCommitChange: { updated, _ in
                            pushUndoSnapshot(page)
                            notebook.pages[safePageIndex] = updated
                            saveNotebook()
                        },
                        onSeekAudio: { recID, ts in
                            if let rec = notebook.recordings.first(where: { $0.id == recID }) {
                                withAnimation(VellumTheme.quickSpring) { showAudioDrawer = true }
                                audioService.play(recording: rec, from: ts)
                            }
                        },
                        onLassoActionReady: { selected, _ in
                            lassoStrokes = selected
                            withAnimation(VellumTheme.quickSpring) { showLassoBar = true }
                        },
                        onPencilDoubleTap: handlePencilDoubleTap,
                        onPencilSqueeze: handlePencilSqueeze,
                        onUndoGesture: performUndo,
                        onRedoGesture: performRedo,
                        onCanvasTap: { loc in
                            if toolState.tool == .textBox {
                                let newBox = TextBoxItem(
                                    text: "Type here…",
                                    x: max(20, min(logicalSize.width - 280, loc.x - 16)),
                                    y: max(20, min(logicalSize.height - 80, loc.y - 16)),
                                    width: 280,
                                    fontSize: 17,
                                    colorHex: page.paperTone.defaultInkHex
                                )
                                notebook.pages[safePageIndex].textBoxes.append(newBox)
                                selectedTextBoxID = newBox.id
                                editingTextBoxID = newBox.id
                                toolState.tool = .pan
                                saveNotebook()
                            } else if toolState.tool == .pan {
                                if editingTextBoxID != nil || selectedTextBoxID != nil {
                                    editingTextBoxID = nil
                                    selectedTextBoxID = nil
                                    saveNotebook()
                                }
                            }
                        }
                    ) {
                        // Interactive Page Overlays rendered inside the zoomed page coordinate space!
                        ZStack(alignment: .topLeading) {
                            Color.clear
                                .frame(width: logicalSize.width, height: logicalSize.height)
                                .contentShape(Rectangle())
                                .onTapGesture { loc in
                                    if toolState.tool == .textBox {
                                        let newBox = TextBoxItem(
                                            text: "Type here…",
                                            x: max(20, min(logicalSize.width - 280, loc.x - 16)),
                                            y: max(20, min(logicalSize.height - 80, loc.y - 16)),
                                            width: 280,
                                            fontSize: 17,
                                            colorHex: page.paperTone.defaultInkHex
                                        )
                                        notebook.pages[safePageIndex].textBoxes.append(newBox)
                                        selectedTextBoxID = newBox.id
                                        editingTextBoxID = newBox.id
                                        toolState.tool = .pan
                                        saveNotebook()
                                    } else {
                                        editingTextBoxID = nil
                                        selectedTextBoxID = nil
                                        saveNotebook()
                                    }
                                }

                            // Embedded Images (draggable + resizable via context menu)
                            ForEach(Array(page.images.enumerated()), id: \.element.id) { idx, imgItem in
                                if let uiImg = PDFDocumentService.shared.loadImage(filename: imgItem.filename) {
                                    Image(uiImage: uiImg)
                                        .resizable()
                                        .scaledToFit()
                                        .frame(width: imgItem.width, height: imgItem.height)
                                        .rotationEffect(.degrees(imgItem.rotationDegrees))
                                        .position(x: imgItem.x + imgItem.width / 2, y: imgItem.y + imgItem.height / 2)
                                        .gesture(
                                            DragGesture().onChanged { val in
                                                notebook.pages[safePageIndex].images[idx].x = val.location.x - imgItem.width / 2
                                                notebook.pages[safePageIndex].images[idx].y = val.location.y - imgItem.height / 2
                                            }.onEnded { _ in saveNotebook() }
                                        )
                                        .contextMenu {
                                            Button("Larger (+25%)") {
                                                notebook.pages[safePageIndex].images[idx].width *= 1.25
                                                notebook.pages[safePageIndex].images[idx].height *= 1.25
                                                saveNotebook()
                                            }
                                            Button("Smaller (-20%)") {
                                                notebook.pages[safePageIndex].images[idx].width = max(60, imgItem.width * 0.8)
                                                notebook.pages[safePageIndex].images[idx].height = max(60, imgItem.height * 0.8)
                                                saveNotebook()
                                            }
                                            Button("Rotate 90°") {
                                                notebook.pages[safePageIndex].images[idx].rotationDegrees += 90
                                                saveNotebook()
                                            }
                                            Button("Delete", role: .destructive) {
                                                notebook.pages[safePageIndex].images.remove(at: idx)
                                                saveNotebook()
                                            }
                                        }
                                }
                            }

                            // Interactive Draggable Rich Text Boxes
                            ForEach(Array(page.textBoxes.enumerated()), id: \.element.id) { idx, box in
                                interactiveTextBox(index: idx, box: box)
                            }

                            // Interactive Stickers & Stamps
                            ForEach(Array(page.stickers.enumerated()), id: \.element.id) { idx, sticker in
                                stickerOverlay(index: idx, sticker: sticker)
                            }

                            // Draggable Cross-Notebook Hyperlinks
                            ForEach(Array(page.links.enumerated()), id: \.element.id) { idx, link in
                                Button {
                                    onJumpToNotebook(link.targetNotebookID, link.targetPageID)
                                } label: {
                                    Label(link.label, systemImage: "link")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(VellumTheme.sapphire, in: Capsule())
                                        .shadow(color: .black.opacity(0.18), radius: 4, y: 2)
                                }
                                .position(x: link.x, y: link.y)
                                .gesture(
                                    DragGesture().onChanged { val in
                                        notebook.pages[safePageIndex].links[idx].x = val.location.x
                                        notebook.pages[safePageIndex].links[idx].y = val.location.y
                                    }.onEnded { _ in saveNotebook() }
                                )
                                .contextMenu {
                                    Button("Remove Link", role: .destructive) {
                                        notebook.pages[safePageIndex].links.remove(at: idx)
                                        saveNotebook()
                                    }
                                }
                            }

                            // Draggable Comment Pins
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
                                        .foregroundStyle(.white)
                                        .padding(8)
                                        .background(VellumTheme.brass, in: Circle())
                                        .shadow(color: .black.opacity(0.2), radius: 4, y: 2)
                                }
                                .position(x: comment.x, y: comment.y)
                                .gesture(
                                    DragGesture().onChanged { val in
                                        notebook.pages[safePageIndex].comments[idx].x = val.location.x
                                        notebook.pages[safePageIndex].comments[idx].y = val.location.y
                                    }.onEnded { _ in saveNotebook() }
                                )
                            }

                            // Drafting Ruler Overlay
                            RulerOverlayView(state: $rulerState, useMetric: settings.rulerUsesMetric)
                        }
                        .frame(width: logicalSize.width, height: logicalSize.height)
                    }

                    // REAL WORKING ZOOM WINDOW (Magnified Auto-Advance Writing Strip)
                    if showZoomWindow && !isPresentationMode {
                        ZoomWindowView(
                            page: currentPageBinding,
                            pageSize: logicalSize,
                            toolState: activeToolStateSnapshot(),
                            onCommit: { updated in
                                pushUndoSnapshot(page)
                                notebook.pages[safePageIndex] = updated
                                saveNotebook()
                            },
                            onClose: {
                                withAnimation(VellumTheme.quickSpring) { showZoomWindow = false }
                            }
                        )
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                    }

                    // Bottom Dock (optional user setting!)
                    if !isPresentationMode && settings.toolbarDockPosition == .bottom {
                        FloatingToolbarView(
                            toolState: $toolState,
                            showRuler: $rulerState.isVisible,
                            showZoomWindow: $showZoomWindow,
                            settings: settings,
                            canUndo: !undoStack.isEmpty,
                            canRedo: !redoStack.isEmpty,
                            isCompact: isCompact,
                            tapeCount: page.tapes.count,
                            anyTapeHidden: anyTapeHidden,
                            onToggleAllTapes: toggleAllTapes,
                            onUndo: performUndo,
                            onRedo: performRedo,
                            onOpenStickers: { showStickersSheet = true }
                        )
                        .padding(.horizontal, isCompact ? 8 : 16)
                        .padding(.vertical, 6)
                    }

                    // Bottom Status Bar
                    if !isPresentationMode {
                        bottomStatusBar
                    }
                }

                // Side-by-Side Split Reference Pane (iPad)
                if showSplitReference && !isCompact {
                    Divider()
                    splitReferencePane
                        .frame(width: 360)
                }
            }

            // Presentation Mode Exit Pill
            if isPresentationMode {
                VStack {
                    Spacer()
                    HStack(spacing: 14) {
                        Image(systemName: "dot.radiowaves.left.and.right").foregroundStyle(VellumTheme.vermilion)
                        Text("Presentation · Laser Active").font(.caption.weight(.semibold))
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
                        withAnimation(VellumTheme.quickSpring) { showThumbnailStrip.toggle() }
                    } label: {
                        Image(systemName: showThumbnailStrip ? "sidebar.left" : "rectangle.grid.1x2")
                    }
                    .help("Page Thumbnails")

                    Button {
                        withAnimation(VellumTheme.quickSpring) { showAudioDrawer.toggle() }
                    } label: {
                        Image(systemName: audioService.isRecording ? "waveform.circle.fill" : "mic")
                            .foregroundStyle(audioService.isRecording ? VellumTheme.vermilion : VellumTheme.inkPrimary)
                    }
                    .help("Audio Sync")

                    Button { showLayersPanel = true } label: { Image(systemName: "square.3.layers.3d") }
                        .help("Layers")

                    Button { showCalculator = true } label: { Image(systemName: "function") }
                        .help("Math & Grapher")

                    Button { showAIAssistant = true } label: {
                        Image(systemName: "sparkles").foregroundStyle(VellumTheme.brass)
                    }
                    .help("Study AI")

                    Button {
                        withAnimation(VellumTheme.quickSpring) { showSplitReference.toggle() }
                    } label: {
                        Image(systemName: showSplitReference ? "rectangle.split.2x1.fill" : "rectangle.split.2x1")
                    }
                    .help("Split Reference View")
                }

                Menu {
                    Button { showPagesPanel = true } label: { Label("Pages Organizer", systemImage: "rectangle.grid.2x2") }
                    Button { showLayersPanel = true } label: { Label("Layers", systemImage: "square.3.layers.3d") }
                    Button { withAnimation { showAudioDrawer.toggle() } } label: { Label("Audio Studio", systemImage: "mic") }
                    Button { showCalculator = true } label: { Label("Math & Grapher", systemImage: "function") }
                    Button { showAIAssistant = true } label: { Label("Study AI Assistant", systemImage: "sparkles") }
                    Divider()
                    Button { showTemplateMenu = true } label: { Label("Page Template & Tone", systemImage: "doc.plaintext") }
                    Button { showHyperlinkPicker = true } label: { Label("Insert Hyperlink", systemImage: "link") }
                    Button { showAddComment = true } label: { Label("Add Comment Pin", systemImage: "bubble.left") }
                    PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                        Label("Insert Photo", systemImage: "photo.on.rectangle")
                    }
                    Divider()
                    Button {
                        settings.toolbarDockPosition = (settings.toolbarDockPosition == .top ? .bottom : .top)
                    } label: {
                        Label(
                            settings.toolbarDockPosition == .top ? "Move Toolbar to Bottom" : "Move Toolbar to Top",
                            systemImage: settings.toolbarDockPosition == .top ? "dock.arrow.down.rectangle" : "dock.arrow.up.rectangle"
                        )
                    }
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
                    Button { showExportSheet = true } label: { Label("Export & Share (PDF / PNG)", systemImage: "square.and.arrow.up") }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .onAppear {
            store.markOpened(notebook.id)
            if let targetPage = initialPageID,
               let idx = notebook.pages.firstIndex(where: { $0.id == targetPage }) {
                currentPageIndex = idx
            }
            toolState.activeLayerID = notebook.pages[safePageIndex].layers.first?.id
            toolState.stabilization = settings.defaultStabilization
            toolState.stylusInputMode = settings.stylusInputMode
            toolState.simulateVelocityPressure = settings.simulateVelocityPressure
            toolState.palmMaxRadius = CGFloat(settings.palmMaxRadius)
            toolState.autoShapeRecognition = settings.autoShapeRecognition
            toolState.shapeHoldDuration = settings.shapeHoldDuration
            toolState.scribbleToErase = settings.scribbleToErase
            toolState.colorHex = notebook.pages[safePageIndex].paperTone.isDark ? "#F4F1EC" : "#2648E5"
            showThumbnailStrip = settings.showThumbnailStripDefault
        }
        .onChange(of: selectedPhotoItem) { newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self),
                   let img = UIImage(data: data),
                   let filename = PDFDocumentService.shared.saveImportedImage(img) {
                    let ratio = img.size.height / max(1, img.size.width)
                    let width: CGFloat = 280
                    notebook.pages[safePageIndex].images.append(EmbeddedImageItem(filename: filename, x: 160, y: 180, width: width, height: width * ratio))
                    saveNotebook()
                }
                selectedPhotoItem = nil
            }
        }
        .onDisappear { saveNotebook() }
        .sheet(isPresented: $showLayersPanel) {
            LayersPanelView(page: currentPageBinding, activeLayerID: $toolState.activeLayerID, onCommit: bumpRevisionAndSave)
        }
        .sheet(isPresented: $showPagesPanel) {
            PagesOrganizerView(notebook: $notebook, currentPageIndex: $currentPageIndex, onCommit: saveNotebook)
        }
        .sheet(isPresented: $showStickersSheet) {
            StickersPickerView { content, isStamp, colorHex in
                notebook.pages[safePageIndex].stickers.append(StickerItem(content: content, isStamp: isStamp, colorHex: colorHex, x: logicalSize.width * 0.45, y: 260))
                saveNotebook()
                VellumTheme.lightImpact()
            }
        }
        .sheet(isPresented: $showCalculator) {
            CalculatorToolSheet { resultLine in
                notebook.pages[safePageIndex].textBoxes.append(
                    TextBoxItem(text: resultLine, x: 120, y: 220, width: 320, fontSize: 17, colorHex: "#1F8A62", backgroundHex: "#EEF5F0", isBold: true)
                )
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
                notebook.pages[safePageIndex].textBoxes.append(
                    TextBoxItem(text: generated, x: 80, y: 180, width: 420, fontSize: 15, colorHex: page.paperTone.defaultInkHex, backgroundHex: page.paperTone.isDark ? "#23262D" : "#F6EFE0")
                )
                saveNotebook()
            }
        }
        .sheet(isPresented: $showExportSheet) {
            ExportNotebookSheet(notebook: notebook, currentPageIndex: safePageIndex)
        }
        .sheet(isPresented: $showHyperlinkPicker) {
            HyperlinkPickerView(store: store) { label, targetNB, targetPage in
                notebook.pages[safePageIndex].links.append(PageLinkItem(label: label, targetNotebookID: targetNB, targetPageID: targetPage, x: 240, y: 160))
                saveNotebook()
            }
        }
        .sheet(isPresented: $showTemplateMenu) { templateSwapSheet }
        .alert("Add Comment Pin", isPresented: $showAddComment) {
            TextField("Your note or question", text: $newCommentText)
            Button("Add") {
                if !newCommentText.trimmingCharacters(in: .whitespaces).isEmpty {
                    notebook.pages[safePageIndex].comments.append(CommentPin(text: newCommentText, x: logicalSize.width - 120, y: 220))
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

    // MARK: - Thumbnail Filmstrip

    private var thumbnailStrip: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                ForEach(Array(notebook.pages.enumerated()), id: \.element.id) { idx, p in
                    Button {
                        currentPageIndex = idx
                        toolState.activeLayerID = p.layers.first?.id
                        VellumTheme.selectionHaptic()
                    } label: {
                        VStack(spacing: 4) {
                            ZStack(alignment: .topTrailing) {
                                RoundedRectangle(cornerRadius: 7)
                                    .fill(Color(hexString: p.paperTone.backgroundHex))
                                    .frame(width: 84, height: 108)
                                    .overlay(
                                        Image(systemName: p.template.systemIcon)
                                            .font(.system(size: 18))
                                            .foregroundStyle(Color(hexString: p.paperTone.lineHex))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 7)
                                            .strokeBorder(idx == safePageIndex ? VellumTheme.sapphire : VellumTheme.hairline, lineWidth: idx == safePageIndex ? 2.5 : 1)
                                    )
                                    .shadow(color: .black.opacity(0.08), radius: 4, y: 2)
                                if p.isBookmarked {
                                    Image(systemName: "bookmark.fill")
                                        .font(.system(size: 10))
                                        .foregroundStyle(VellumTheme.brass)
                                        .padding(4)
                                }
                            }
                            Text("\(idx + 1)")
                                .font(VellumTheme.mono(10, weight: idx == safePageIndex ? .bold : .regular))
                                .foregroundStyle(idx == safePageIndex ? VellumTheme.sapphire : VellumTheme.inkSecondary)
                        }
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    addBlankPage()
                } label: {
                    VStack(spacing: 4) {
                        RoundedRectangle(cornerRadius: 7)
                            .strokeBorder(VellumTheme.sapphire.opacity(0.45), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                            .frame(width: 84, height: 52)
                            .overlay(Image(systemName: "plus").foregroundStyle(VellumTheme.sapphire))
                        Text("Add Page")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(VellumTheme.sapphire)
                    }
                }
                .buttonStyle(.plain)
            }
            .padding(.vertical, 14)
        }
        .background(VellumTheme.surfaceElevated)
    }

    // MARK: - Audio Live Mini-Pill

    private var audioMiniPill: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(audioService.isRecording ? VellumTheme.vermilion : VellumTheme.sage)
                .frame(width: 8, height: 8)
            Text(audioService.isRecording ? "REC" : "PLAY")
                .font(.system(size: 10, weight: .bold))
            Text(String(format: "%02d:%02d", Int(audioService.currentTime) / 60, Int(audioService.currentTime) % 60))
                .font(VellumTheme.mono(11, weight: .semibold))
            Button {
                withAnimation(VellumTheme.quickSpring) { showAudioDrawer = true }
            } label: {
                Text("Open").font(.caption2.weight(.semibold)).foregroundStyle(VellumTheme.sapphire)
            }
            if audioService.isRecording {
                Button {
                    if let saved = audioService.stopRecording() {
                        notebook.recordings.insert(saved, at: 0)
                        saveNotebook()
                        showToast("Recording saved & synced!")
                    }
                } label: {
                    Image(systemName: "stop.circle.fill").foregroundStyle(VellumTheme.vermilion)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 5)
        .vellumGlassPill(cornerRadius: 16)
    }

    // MARK: - Rich Text Formatting Bar

    private func textFormattingBar(index: Int) -> some View {
        let box = notebook.pages[safePageIndex].textBoxes[index]
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Button("Done") {
                    editingTextBoxID = nil
                    selectedTextBoxID = nil
                    saveNotebook()
                }
                .font(.caption.weight(.bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(VellumTheme.sapphire, in: Capsule())

                Button { editingTextBoxID = box.id } label: { Image(systemName: "keyboard") }
                    .buttonStyle(.bordered)

                Divider().frame(height: 18)

                // Font family picker
                ForEach(TextFontFamily.allCases) { fam in
                    let active = (box.fontFamily ?? (box.useSerif ? .serif : .sans)) == fam
                    Button(fam.displayName) {
                        notebook.pages[safePageIndex].textBoxes[index].fontFamily = fam
                        notebook.pages[safePageIndex].textBoxes[index].useSerif = (fam == .serif)
                        saveNotebook()
                    }
                    .font(.caption2.weight(active ? .bold : .regular))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(active ? VellumTheme.sapphireSoft : Color.clear, in: Capsule())
                }

                Divider().frame(height: 18)

                Button { notebook.pages[safePageIndex].textBoxes[index].fontSize = max(10, box.fontSize - 2); saveNotebook() } label: { Text("A−").font(.caption.weight(.semibold)) }
                Text("\(Int(box.fontSize))").font(VellumTheme.mono(11))
                Button { notebook.pages[safePageIndex].textBoxes[index].fontSize = min(64, box.fontSize + 2); saveNotebook() } label: { Text("A+").font(.caption.weight(.semibold)) }

                Divider().frame(height: 18)

                Button { notebook.pages[safePageIndex].textBoxes[index].isBold.toggle(); saveNotebook() } label: {
                    Text("B").font(.caption.weight(.black))
                        .foregroundStyle(box.isBold ? VellumTheme.sapphire : VellumTheme.inkPrimary)
                }
                Button { notebook.pages[safePageIndex].textBoxes[index].isItalic.toggle(); saveNotebook() } label: {
                    Text("I").italic().font(.caption.weight(.semibold))
                        .foregroundStyle(box.isItalic ? VellumTheme.sapphire : VellumTheme.inkPrimary)
                }
                Button { notebook.pages[safePageIndex].textBoxes[index].isUnderline.toggle(); saveNotebook() } label: {
                    Text("U").underline().font(.caption.weight(.semibold))
                        .foregroundStyle(box.isUnderline ? VellumTheme.sapphire : VellumTheme.inkPrimary)
                }

                Divider().frame(height: 18)

                Button {
                    notebook.pages[safePageIndex].textBoxes[index].text += "\n• "
                    editingTextBoxID = box.id
                } label: { Image(systemName: "list.bullet") }
                Button {
                    notebook.pages[safePageIndex].textBoxes[index].text += "\n☐ "
                    editingTextBoxID = box.id
                } label: { Image(systemName: "checklist") }

                Button {
                    notebook.pages[safePageIndex].textBoxes[index].width = max(140, box.width - 40); saveNotebook()
                } label: { Image(systemName: "arrow.right.to.line.compact") }
                Button {
                    notebook.pages[safePageIndex].textBoxes[index].width = min(740, box.width + 40); saveNotebook()
                } label: { Image(systemName: "arrow.left.and.right") }

                Button(role: .destructive) {
                    notebook.pages[safePageIndex].textBoxes.remove(at: index)
                    editingTextBoxID = nil
                    selectedTextBoxID = nil
                    saveNotebook()
                } label: { Image(systemName: "trash") }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
        }
        .vellumGlassPill(cornerRadius: 16)
        .padding(.horizontal, 12)
    }

    // MARK: - Interactive Text Box

    private func interactiveTextBox(index: Int, box: TextBoxItem) -> some View {
        let isEditing = editingTextBoxID == box.id
        let isSelected = selectedTextBoxID == box.id || isEditing
        let font = textBoxFont(box)

        return Group {
            if isEditing {
                TextEditor(text: Binding(
                    get: { notebook.pages[safePageIndex].textBoxes[index].text },
                    set: { notebook.pages[safePageIndex].textBoxes[index].text = $0 }
                ))
                .font(font)
                .foregroundStyle(Color(hexString: box.colorHex))
                .frame(width: box.width)
                .frame(minHeight: 54)
                .scrollContentBackground(.hidden)
                .padding(8)
                .background(Color(hexString: box.backgroundHex ?? notebook.pages[safePageIndex].paperTone.backgroundHex).opacity(0.95), in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(VellumTheme.sapphire, lineWidth: 1.8))
            } else {
                Text(box.text)
                    .font(font)
                    .underline(box.isUnderline)
                    .foregroundStyle(Color(hexString: box.colorHex))
                    .multilineTextAlignment(box.alignment == .center ? .center : (box.alignment == .trailing ? .trailing : .leading))
                    .padding(.horizontal, box.backgroundHex != nil ? 10 : 4)
                    .padding(.vertical, box.backgroundHex != nil ? 6 : 2)
                    .frame(width: box.width, alignment: box.alignment == .center ? .center : (box.alignment == .trailing ? .trailing : .leading))
                    .background(
                        Group {
                            if let bg = box.backgroundHex {
                                RoundedRectangle(cornerRadius: 7).fill(Color(hexString: bg).opacity(0.92))
                            }
                        }
                    )
                    .overlay(
                        Group {
                            if isSelected {
                                RoundedRectangle(cornerRadius: 7)
                                    .strokeBorder(VellumTheme.sapphire, style: StrokeStyle(lineWidth: 1.4, dash: [4, 3]))
                            }
                        }
                    )
                    .onTapGesture {
                        if selectedTextBoxID == box.id {
                            editingTextBoxID = box.id
                        } else {
                            selectedTextBoxID = box.id
                        }
                    }
            }
        }
        .position(x: box.x + box.width / 2, y: box.y + 30)
        .gesture(
            DragGesture()
                .onChanged { val in
                    if !isEditing {
                        notebook.pages[safePageIndex].textBoxes[index].x = val.location.x - box.width / 2
                        notebook.pages[safePageIndex].textBoxes[index].y = val.location.y - 30
                    }
                }
                .onEnded { _ in saveNotebook() }
        )
    }

    private func textBoxFont(_ box: TextBoxItem) -> Font {
        let family = box.fontFamily ?? (box.useSerif ? .serif : .sans)
        let weight: Font.Weight = box.isBold ? .bold : .regular
        let design: Font.Design
        switch family {
        case .sans: design = .default
        case .serif: design = .serif
        case .mono: design = .monospaced
        case .rounded: design = .rounded
        }
        let base = Font.system(size: box.fontSize, weight: weight, design: design)
        return box.isItalic ? base.italic() : base
    }

    // MARK: - Lasso Action Bar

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
                            notebook.pages[safePageIndex].textBoxes.append(
                                TextBoxItem(text: txt, x: 140, y: 180, width: 320, fontSize: 16, colorHex: notebook.pages[safePageIndex].paperTone.defaultInkHex)
                            )
                            notebook.pages[safePageIndex].ocrText += "\n" + txt
                            saveNotebook()
                            showToast("Converted to text!")
                        } else {
                            showToast("No readable text found")
                        }
                    }
                }
                .buttonStyle(.bordered)

                Button("Solve Math") {
                    Task {
                        let txt = await HandwritingOCRService.shared.recognizeText(from: lassoStrokes, pageSize: notebook.orientation.logicalSize)
                        let eval = MathEngine.solve(txt)
                        notebook.pages[safePageIndex].textBoxes.append(
                            TextBoxItem(text: "= \(eval.resultText)", x: 240, y: 240, width: 220, fontSize: 18, colorHex: "#1F8A62", isBold: true)
                        )
                        saveNotebook()
                        showToast("\(eval.expression) → \(eval.resultText)")
                    }
                }
                .buttonStyle(.bordered)

                Button("Flashcard") {
                    Task {
                        let txt = await HandwritingOCRService.shared.recognizeText(from: lassoStrokes, pageSize: notebook.orientation.logicalSize)
                        let deck = store.decks.first ?? store.createDeck(title: notebook.title)
                        store.addFlashcard(deckID: deck.id, front: txt.isEmpty ? "Review this concept" : txt, back: "From \(notebook.title) · p.\(safePageIndex + 1)", sourceNotebookID: notebook.id, sourcePageID: notebook.pages[safePageIndex].id)
                        showToast("Saved card to \(deck.title)!")
                    }
                }
                .buttonStyle(.bordered)

                Button("Duplicate") {
                    let copies = lassoStrokes.map { s -> InkStroke in
                        var c = s.translated(dx: 28, dy: 28); c.id = UUID(); return c
                    }
                    notebook.pages[safePageIndex].strokes.append(contentsOf: copies)
                    bumpRevisionAndSave()
                }
                .buttonStyle(.bordered)

                Button("−") { scaleLasso(by: 0.85) }.buttonStyle(.bordered)
                Button("+") { scaleLasso(by: 1.18) }.buttonStyle(.bordered)

                ForEach(["#2648E5", "#A32929", "#1F8A62", "#18181D"], id: \.self) { hex in
                    Circle().fill(Color(hexString: hex)).frame(width: 20, height: 20)
                        .onTapGesture {
                            let ids = Set(lassoStrokes.map(\.id))
                            for i in notebook.pages[safePageIndex].strokes.indices where ids.contains(notebook.pages[safePageIndex].strokes[i].id) {
                                notebook.pages[safePageIndex].strokes[i].colorHex = hex
                            }
                            bumpRevisionAndSave()
                        }
                }

                Button(role: .destructive) {
                    let ids = Set(lassoStrokes.map(\.id))
                    notebook.pages[safePageIndex].strokes.removeAll { ids.contains($0.id) }
                    lassoStrokes = []; showLassoBar = false
                    bumpRevisionAndSave()
                } label: { Image(systemName: "trash") }
                .buttonStyle(.bordered)

                Button("Done") { lassoStrokes = []; showLassoBar = false }
                    .font(.caption.weight(.semibold))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
        }
        .vellumGlassPill(cornerRadius: 18)
        .padding(.horizontal, 12)
    }

    private func scaleLasso(by factor: CGFloat) {
        let ids = Set(lassoStrokes.map(\.id))
        guard let first = lassoStrokes.first else { return }
        let union = lassoStrokes.dropFirst().reduce(first.boundingBox) { $0.union($1.boundingBox) }
        let center = CGPoint(x: union.midX, y: union.midY)
        for i in notebook.pages[safePageIndex].strokes.indices where ids.contains(notebook.pages[safePageIndex].strokes[i].id) {
            notebook.pages[safePageIndex].strokes[i] = notebook.pages[safePageIndex].strokes[i].scaled(around: center, scaleX: factor, scaleY: factor)
        }
        lassoStrokes = notebook.pages[safePageIndex].strokes.filter { ids.contains($0.id) }
        bumpRevisionAndSave()
    }

    // MARK: - Sticker Overlay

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
                Text(sticker.content).font(.system(size: 42))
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
            Button("Larger (+25%)") { notebook.pages[safePageIndex].stickers[index].scale *= 1.25; saveNotebook() }
            Button("Smaller (-20%)") { notebook.pages[safePageIndex].stickers[index].scale = max(0.4, sticker.scale * 0.8); saveNotebook() }
            Button("Rotate 15°") { notebook.pages[safePageIndex].stickers[index].rotationDegrees += 15; saveNotebook() }
            Button("Delete", role: .destructive) { notebook.pages[safePageIndex].stickers.remove(at: index); saveNotebook() }
        }
    }

    // MARK: - Bottom Bar

    private var bottomStatusBar: some View {
        HStack(spacing: 12) {
            Button { if safePageIndex > 0 { currentPageIndex = safePageIndex - 1 } } label: {
                Image(systemName: "chevron.left")
            }.disabled(safePageIndex == 0)

            Button { showPagesPanel = true } label: {
                Text("Page \(safePageIndex + 1) / \(notebook.pages.count)")
                    .font(VellumTheme.mono(12, weight: .semibold))
                    .foregroundStyle(VellumTheme.inkPrimary)
            }

            Button {
                if safePageIndex < notebook.pages.count - 1 { currentPageIndex = safePageIndex + 1 }
                else { addBlankPage() }
            } label: {
                Image(systemName: safePageIndex < notebook.pages.count - 1 ? "chevron.right" : "plus.circle.fill")
                    .foregroundStyle(safePageIndex < notebook.pages.count - 1 ? VellumTheme.inkPrimary : VellumTheme.sapphire)
            }

            Spacer()

            // Quick Zoom Controls
            HStack(spacing: 6) {
                Button { requestedZoomScale = max(0.4, currentZoomScale - 0.25) } label: {
                    Image(systemName: "minus.magnifyingglass").font(.caption)
                }
                Button { requestedZoomScale = 1.0 } label: {
                    Text("\(Int(currentZoomScale * 100))%")
                        .font(VellumTheme.mono(11, weight: .semibold))
                        .foregroundStyle(VellumTheme.inkSecondary)
                }
                Button { requestedZoomScale = min(4.0, currentZoomScale + 0.25) } label: {
                    Image(systemName: "plus.magnifyingglass").font(.caption)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial)
    }

    private var splitReferencePane: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Reference Note").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                Spacer()
                Button { withAnimation { showSplitReference = false } } label: {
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

            if let refID = referenceNotebookID, let refNB = store.notebooks.first(where: { $0.id == refID }) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(refNB.title).font(VellumTheme.serifTitle(20))
                        ForEach(refNB.pages) { p in
                            VStack(alignment: .leading, spacing: 6) {
                                Text("PAGE \(p.index + 1)").font(.system(size: 10, weight: .bold)).foregroundStyle(VellumTheme.sapphire)
                                ForEach(p.textBoxes) { tb in Text(tb.text).font(.subheadline) }
                                if !p.ocrText.isEmpty { Text(p.ocrText).font(.caption).foregroundStyle(.secondary) }
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .vellumCard(cornerRadius: 12)
                        }
                    }
                }
            } else {
                Text("Read another notebook side-by-side while taking notes.")
                    .font(.caption).foregroundStyle(.secondary)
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
                                    // Smart dark-paper ink adaptation!
                                    if tone.isDark && UIColor(hexString: toolState.colorHex).isDarkColor {
                                        toolState.colorHex = "#F4F1EC"
                                    } else if !tone.isDark && toolState.colorHex.uppercased() == "#F4F1EC" {
                                        toolState.colorHex = "#18181D"
                                    }
                                    bumpRevisionAndSave()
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
                            bumpRevisionAndSave()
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
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Done") { showTemplateMenu = false } } }
        }
    }

    // MARK: - Helpers

    private func activeToolStateSnapshot() -> CanvasToolState {
        var copy = toolState
        copy.stylusInputMode = settings.stylusInputMode
        copy.simulateVelocityPressure = settings.simulateVelocityPressure
        copy.palmMaxRadius = CGFloat(settings.palmMaxRadius)
        copy.autoShapeRecognition = settings.autoShapeRecognition
        copy.shapeHoldDuration = settings.shapeHoldDuration
        copy.scribbleToErase = settings.scribbleToErase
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

    private func addBlankPage() {
        let newPage = NotePage(index: notebook.pages.count, template: notebook.defaultTemplate, paperTone: notebook.defaultPaperTone, isInfiniteCanvas: notebook.isWhiteboard)
        notebook.pages.append(newPage)
        currentPageIndex = notebook.pages.count - 1
        saveNotebook()
    }

    private func toggleAllTapes() {
        let anyHidden = notebook.pages[safePageIndex].tapes.contains { !$0.isRevealed }
        for i in notebook.pages[safePageIndex].tapes.indices {
            notebook.pages[safePageIndex].tapes[i].isRevealed = anyHidden
        }
        bumpRevisionAndSave()
    }

    private func pushUndoSnapshot(_ oldPage: NotePage) {
        undoStack.append(oldPage)
        if undoStack.count > 60 { undoStack.removeFirst() }
        redoStack.removeAll()
    }

    private func performUndo() {
        guard let prev = undoStack.popLast() else { return }
        redoStack.append(notebook.pages[safePageIndex])
        var restored = prev
        restored.revision = notebook.pages[safePageIndex].revision + 1
        notebook.pages[safePageIndex] = restored
        saveNotebook()
        VellumTheme.selectionHaptic()
    }

    private func performRedo() {
        guard let next = redoStack.popLast() else { return }
        undoStack.append(notebook.pages[safePageIndex])
        var restored = next
        restored.revision = notebook.pages[safePageIndex].revision + 1
        notebook.pages[safePageIndex] = restored
        saveNotebook()
        VellumTheme.selectionHaptic()
    }

    private func handlePencilDoubleTap() { applyPencilAction(settings.doubleTapAction) }
    private func handlePencilSqueeze() { applyPencilAction(settings.squeezeAction) }

    private func applyPencilAction(_ action: SqueezeAction) {
        switch action {
        case .toggleEraser: toolState.tool = toolState.tool == .eraser ? .pen : .eraser
        case .cycleFavorites:
            guard !settings.favoritePens.isEmpty else { return }
            let next = settings.favoritePens.first(where: { $0.colorHex != toolState.colorHex || $0.brush != toolState.brush }) ?? settings.favoritePens[0]
            toolState.brush = next.brush; toolState.colorHex = next.colorHex; toolState.width = next.width
            toolState.tool = next.brush.isHighlighter ? .highlighter : .pen
        case .togglePalette: toolState.tool = .pen
        case .undo: performUndo()
        }
        VellumTheme.selectionHaptic()
    }

    private func bumpRevisionAndSave() {
        notebook.pages[safePageIndex].revision += 1
        saveNotebook()
    }

    private func saveNotebook() { store.updateNotebook(notebook) }

    private func showToast(_ msg: String) {
        toastMessage = msg
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) {
            if toastMessage == msg { toastMessage = nil }
        }
    }
}
