import SwiftUI

// MARK: - Math Calculator & Equation Solver Sheet

struct CalculatorToolSheet: View {
    @State private var input = "2x + 5 = 17"
    @State private var history: [MathEvaluation] = []
    var onInsertResult: (String) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    TextField("Expression or equation (e.g. sqrt(144) or 3x - 4 = 11)", text: $input)
                        .font(VellumTheme.mono(18, weight: .semibold))
                        .padding(14)
                        .background(VellumTheme.surfaceSecondary, in: RoundedRectangle(cornerRadius: 14))
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)

                    HStack(spacing: 10) {
                        Button {
                            let eval = MathEngine.solve(input)
                            history.insert(eval, at: 0)
                            VellumTheme.lightImpact()
                        } label: {
                            Label("Solve", systemImage: "equal.circle.fill")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(VellumTheme.sapphire, in: RoundedRectangle(cornerRadius: 12))
                        }

                        if let latest = history.first {
                            Button {
                                onInsertResult("\(latest.expression)  →  \(latest.resultText)")
                                dismiss()
                            } label: {
                                Label("Insert", systemImage: "plus.square.fill")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(VellumTheme.sapphire)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 10)
                                    .background(VellumTheme.sapphire.opacity(0.14), in: RoundedRectangle(cornerRadius: 12))
                            }
                        }
                    }
                }
                .padding(.horizontal)

                // Quick keypad chips
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(["+", "-", "*", "/", "^2", "sqrt(", "sin(", "cos(", "pi", "x", "="], id: \.self) { token in
                            Button(token) { input += token }
                                .font(VellumTheme.mono(14))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(VellumTheme.surfacePrimary, in: RoundedRectangle(cornerRadius: 10))
                                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(VellumTheme.hairline))
                        }
                    }
                    .padding(.horizontal)
                }

                List {
                    ForEach(history) { item in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(item.expression)
                                    .font(VellumTheme.mono(14))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text(item.resultText)
                                    .font(VellumTheme.mono(18, weight: .bold))
                                    .foregroundStyle(VellumTheme.sage)
                            }
                            ForEach(item.steps, id: \.self) { step in
                                Text("• \(step)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            .padding(.top, 10)
            .navigationTitle("Math Solver")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            }
        }
    }
}

// MARK: - AI Study Assistant Sheet

struct AIAssistantSheet: View {
    let sourceText: String
    let notebookTitle: String
    let notebookID: UUID
    let pageID: UUID?
    @ObservedObject var store: StorageManager
    @ObservedObject var settings: AppSettings
    var onInsertText: (String) -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var output = ""
    @State private var isWorking = false
    @State private var quizQuestions: [QuizQuestion] = []
    @State private var quizAnswers: [UUID: Int] = [:]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(settings.useLocalAIOnly ? "Running 100% On-Device (Private NLP)" : "Connected to Optional AI Endpoint")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(VellumTheme.sage)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(VellumTheme.sage.opacity(0.14), in: Capsule())

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        actionButton("Summarize", icon: "text.alignleft", color: VellumTheme.sapphire) {
                            Task {
                                isWorking = true
                                output = await StudyAIService.shared.summarize(text: sourceText, settings: settings)
                                quizQuestions = []
                                isWorking = false
                            }
                        }
                        actionButton("Clean Up", icon: "wand.and.stars", color: VellumTheme.brass) {
                            output = StudyAIService.shared.cleanupNotes(sourceText)
                            quizQuestions = []
                        }
                        actionButton("Quiz Me", icon: "questionmark.circle", color: VellumTheme.plum) {
                            quizQuestions = StudyAIService.shared.generateQuiz(from: sourceText)
                            output = quizQuestions.isEmpty ? "Add a few more sentences or run OCR first so Vellum can create quiz questions." : ""
                        }
                        actionButton("Make Flashcards", icon: "rectangle.stack.badge.plus", color: VellumTheme.sage) {
                            let deck = store.createDeck(title: "\(notebookTitle) AI Deck", colorHex: "#2A8C6A", notebookID: notebookID)
                            let cards = StudyAIService.shared.generateFlashcards(from: sourceText, deckID: deck.id, notebookID: notebookID, pageID: pageID)
                            store.flashcards.append(contentsOf: cards)
                            store.saveNow()
                            output = "Created \(cards.count) flashcard\(cards.count == 1 ? "" : "s") in deck \"\(deck.title)\". Open Study Hub to review!"
                            VellumTheme.successHaptic()
                        }
                    }

                    if isWorking {
                        HStack {
                            Spacer()
                            ProgressView("Thinking…")
                            Spacer()
                        }
                        .padding()
                    }

                    if !output.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(output)
                                .font(.subheadline)
                                .foregroundStyle(VellumTheme.inkPrimary)
                                .textSelection(.enabled)

                            Button {
                                onInsertText(output)
                                dismiss()
                            } label: {
                                Label("Insert onto Page", systemImage: "arrow.down.doc.fill")
                                    .font(.caption.weight(.semibold))
                            }
                            .buttonStyle(.borderedProminent)
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .vellumCard(cornerRadius: 16)
                    }

                    if !quizQuestions.isEmpty {
                        ForEach(quizQuestions) { q in
                            VStack(alignment: .leading, spacing: 8) {
                                Text(q.prompt)
                                    .font(.subheadline.weight(.semibold))
                                ForEach(Array(q.choices.enumerated()), id: \.offset) { idx, choice in
                                    let picked = quizAnswers[q.id]
                                    let isCorrect = idx == q.correctIndex
                                    Button {
                                        quizAnswers[q.id] = idx
                                        VellumTheme.selectionHaptic()
                                    } label: {
                                        HStack {
                                            Text(choice).font(.caption)
                                            Spacer()
                                            if picked != nil && isCorrect {
                                                Image(systemName: "checkmark.circle.fill").foregroundStyle(VellumTheme.sage)
                                            } else if picked == idx && !isCorrect {
                                                Image(systemName: "xmark.circle.fill").foregroundStyle(VellumTheme.vermilion)
                                            }
                                        }
                                        .padding(10)
                                        .background(VellumTheme.surfaceSecondary, in: RoundedRectangle(cornerRadius: 10))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(14)
                            .vellumCard(cornerRadius: 14)
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("Study Assistant")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    private func actionButton(_ title: String, icon: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .foregroundStyle(color)
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(VellumTheme.inkPrimary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .vellumCard(cornerRadius: 12)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Export & Share Sheet

struct ExportNotebookSheet: View {
    let notebook: Notebook
    let currentPageIndex: Int
    @Environment(\.dismiss) private var dismiss

    @State private var pdfURL: URL?
    @State private var pngURL: URL?
    @State private var mdURL: URL?

    var body: some View {
        NavigationStack {
            List {
                Section("Export Annotated Document") {
                    if let pdfURL {
                        ShareLink(item: pdfURL) {
                            Label("Share Annotated PDF (\(notebook.pages.count) pages)", systemImage: "doc.richtext")
                        }
                    }
                    if let pngURL {
                        ShareLink(item: pngURL) {
                            Label("Share Current Page as PNG (High-Res)", systemImage: "photo")
                        }
                    }
                    if let mdURL {
                        ShareLink(item: mdURL) {
                            Label("Share Text & OCR as Markdown", systemImage: "doc.plaintext")
                        }
                    }
                }
                Section("Details") {
                    LabeledContent("Title", value: notebook.title)
                    LabeledContent("Pages", value: "\(notebook.pages.count)")
                    LabeledContent("Total Strokes", value: "\(notebook.totalStrokeCount)")
                }
            }
            .navigationTitle("Export & Share")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            }
            .onAppear {
                pdfURL = PDFDocumentService.shared.exportNotebookAsPDF(notebook: notebook)
                if currentPageIndex < notebook.pages.count {
                    pngURL = PDFDocumentService.shared.exportPageAsPNG(page: notebook.pages[currentPageIndex], orientation: notebook.orientation)
                }
                mdURL = PDFDocumentService.shared.exportNotebookAsMarkdown(notebook: notebook)
            }
        }
    }
}
