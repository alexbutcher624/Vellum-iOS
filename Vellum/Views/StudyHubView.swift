import SwiftUI

/// Dedicated Study & Active Recall Hub featuring SM-2 spaced repetition flashcards,
/// animated 3D flip review, auto-generation from notebooks, quiz mode, and Pomodoro timer.
struct StudyHubView: View {
    @ObservedObject var store: StorageManager
    @State private var showNewDeck = false
    @State private var newDeckTitle = ""
    @State private var selectedDeck: FlashcardDeck?
    @State private var reviewDeck: FlashcardDeck?
    @State private var showAutoGenerate = false
    @State private var timerSeconds = 25 * 60
    @State private var timerRunning = false
    @State private var timerTask: Timer?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                // Header
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Study Hub")
                            .font(VellumTheme.serifTitle(32, weight: .semibold))
                            .foregroundStyle(VellumTheme.inkPrimary)
                        Text("Spaced repetition flashcards & active recall")
                            .font(.subheadline)
                            .foregroundStyle(VellumTheme.inkSecondary)
                    }
                    Spacer()
                    Menu {
                        Button {
                            showNewDeck = true
                        } label: {
                            Label("New Empty Deck", systemImage: "plus.rectangle.on.rectangle")
                        }
                        Button {
                            showAutoGenerate = true
                        } label: {
                            Label("Generate from Notebook", systemImage: "sparkles")
                        }
                    } label: {
                        Label("New Deck", systemImage: "plus")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(VellumTheme.sapphire, in: Capsule())
                    }
                }
                .padding(.horizontal)

                // Stats + Pomodoro Row
                HStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("DUE TODAY")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(VellumTheme.inkSecondary)
                        Text("\(store.dueCards().count)")
                            .font(VellumTheme.serifTitle(30))
                            .foregroundStyle(VellumTheme.vermilion)
                        Text("of \(store.flashcards.count) total cards")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .vellumCard(cornerRadius: 16)

                    // Compact Focus Timer
                    VStack(alignment: .leading, spacing: 6) {
                        Text("FOCUS TIMER")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(VellumTheme.inkSecondary)
                        Text(formatTimer(timerSeconds))
                            .font(VellumTheme.mono(26, weight: .semibold))
                            .foregroundStyle(timerRunning ? VellumTheme.sage : VellumTheme.inkPrimary)
                        HStack(spacing: 10) {
                            Button {
                                toggleTimer()
                            } label: {
                                Text(timerRunning ? "Pause" : "Start")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background(timerRunning ? VellumTheme.brass : VellumTheme.sage, in: Capsule())
                            }
                            Button {
                                resetTimer()
                            } label: {
                                Text("Reset")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .vellumCard(cornerRadius: 16)
                }
                .padding(.horizontal)

                // Decks Grid
                VStack(alignment: .leading, spacing: 12) {
                    Text("Flashcard Decks")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(VellumTheme.inkSecondary)
                        .textCase(.uppercase)
                        .tracking(0.6)
                        .padding(.horizontal)

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 14)], spacing: 14) {
                        ForEach(store.decks) { deck in
                            let allCards = store.cards(for: deck.id)
                            let due = allCards.filter(\.isDue).count
                            let mastered = allCards.filter { $0.intervalDays >= 3 }.count
                            let progress = allCards.isEmpty ? 0 : Double(mastered) / Double(allCards.count)

                            VStack(alignment: .leading, spacing: 12) {
                                HStack {
                                    Image(systemName: deck.iconName)
                                        .font(.system(size: 18))
                                        .foregroundStyle(Color(hexString: deck.colorHex))
                                        .frame(width: 38, height: 38)
                                        .background(Color(hexString: deck.colorHex).opacity(0.14), in: RoundedRectangle(cornerRadius: 10))
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(deck.title)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(VellumTheme.inkPrimary)
                                        Text("\(allCards.count) cards · \(due) due")
                                            .font(.caption)
                                            .foregroundStyle(due > 0 ? VellumTheme.vermilion : .secondary)
                                    }
                                    Spacer()
                                }

                                ProgressView(value: progress)
                                    .tint(Color(hexString: deck.colorHex))

                                HStack(spacing: 8) {
                                    Button {
                                        reviewDeck = deck
                                    } label: {
                                        Label("Study Now", systemImage: "play.fill")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(.white)
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 8)
                                            .background(Color(hexString: deck.colorHex), in: RoundedRectangle(cornerRadius: 10))
                                    }
                                    .disabled(allCards.isEmpty)

                                    Button {
                                        selectedDeck = deck
                                    } label: {
                                        Image(systemName: "square.and.pencil")
                                            .font(.caption.weight(.semibold))
                                            .frame(width: 36, height: 34)
                                            .background(VellumTheme.surfaceSecondary, in: RoundedRectangle(cornerRadius: 10))
                                    }
                                }
                            }
                            .padding(16)
                            .vellumCard(cornerRadius: 16)
                            .contextMenu {
                                Button(role: .destructive) {
                                    store.deleteDeck(deck)
                                } label: {
                                    Label("Delete Deck", systemImage: "trash")
                                }
                            }
                        }
                    }
                    .padding(.horizontal)
                }
            }
            .padding(.top, 10)
            .padding(.bottom, 36)
        }
        .background(VellumTheme.appBackground)
        .onDisappear { timerTask?.invalidate() }
        .alert("New Flashcard Deck", isPresented: $showNewDeck) {
            TextField("Deck title", text: $newDeckTitle)
            Button("Create") {
                if !newDeckTitle.trimmingCharacters(in: .whitespaces).isEmpty {
                    _ = store.createDeck(title: newDeckTitle.trimmingCharacters(in: .whitespaces))
                }
                newDeckTitle = ""
            }
            Button("Cancel", role: .cancel) { newDeckTitle = "" }
        }
        .sheet(item: $selectedDeck) { deck in
            DeckEditorSheet(store: store, deck: deck)
        }
        .sheet(item: $reviewDeck) { deck in
            FlashcardReviewSheet(store: store, deck: deck)
        }
        .sheet(isPresented: $showAutoGenerate) {
            AutoGenerateDeckSheet(store: store)
        }
    }

    private func toggleTimer() {
        if timerRunning {
            timerTask?.invalidate()
            timerTask = nil
            timerRunning = false
        } else {
            timerRunning = true
            timerTask = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
                if timerSeconds > 0 {
                    timerSeconds -= 1
                } else {
                    timerTask?.invalidate()
                    timerRunning = false
                    VellumTheme.successHaptic()
                }
            }
        }
    }

    private func resetTimer() {
        timerTask?.invalidate()
        timerRunning = false
        timerSeconds = 25 * 60
    }

    private func formatTimer(_ sec: Int) -> String {
        String(format: "%02d:%02d", sec / 60, sec % 60)
    }
}

struct DeckEditorSheet: View {
    @ObservedObject var store: StorageManager
    let deck: FlashcardDeck
    @Environment(\.dismiss) private var dismiss

    @State private var front = ""
    @State private var back = ""

    var body: some View {
        NavigationStack {
            List {
                Section("Add New Card") {
                    TextField("Front (Question / Prompt)", text: $front, axis: .vertical)
                        .lineLimit(2...4)
                    TextField("Back (Answer / Explanation)", text: $back, axis: .vertical)
                        .lineLimit(2...5)
                    Button("Add Flashcard") {
                        guard !front.trimmingCharacters(in: .whitespaces).isEmpty,
                              !back.trimmingCharacters(in: .whitespaces).isEmpty else { return }
                        store.addFlashcard(deckID: deck.id, front: front, back: back)
                        front = ""
                        back = ""
                        VellumTheme.successHaptic()
                    }
                    .buttonStyle(.borderedProminent)
                }

                Section("Cards (\(store.cards(for: deck.id).count))") {
                    ForEach(store.cards(for: deck.id)) { card in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(card.front).font(.subheadline.weight(.semibold))
                            Text(card.back).font(.caption).foregroundStyle(.secondary)
                        }
                        .swipeActions {
                            Button(role: .destructive) {
                                store.deleteFlashcard(card)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                }
            }
            .navigationTitle(deck.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

struct FlashcardReviewSheet: View {
    @ObservedObject var store: StorageManager
    let deck: FlashcardDeck
    @Environment(\.dismiss) private var dismiss

    @State private var queue: [Flashcard] = []
    @State private var currentIndex = 0
    @State private var isFlipped = false
    @State private var reviewedCount = 0

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                if queue.isEmpty || currentIndex >= queue.count {
                    Spacer()
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 56))
                        .foregroundStyle(VellumTheme.sage)
                    Text("Session Complete")
                        .font(VellumTheme.serifTitle(28))
                    Text("You reviewed \(reviewedCount) card\(reviewedCount == 1 ? "" : "s") in \(deck.title).")
                        .foregroundStyle(.secondary)
                    Button("Done") { dismiss() }
                        .buttonStyle(.borderedProminent)
                    Spacer()
                } else {
                    let card = queue[currentIndex]
                    ProgressView(value: Double(currentIndex), total: Double(queue.count))
                        .padding(.horizontal)

                    Text("\(currentIndex + 1) of \(queue.count) · Tap card to flip")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    // 3D Flip Flashcard
                    ZStack {
                        VStack(spacing: 14) {
                            Text(isFlipped ? "ANSWER" : "QUESTION")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(isFlipped ? VellumTheme.sage : VellumTheme.sapphire)
                                .tracking(1.1)
                            Spacer()
                            Text(isFlipped ? card.back : card.front)
                                .font(VellumTheme.serifTitle(22, weight: .medium))
                                .foregroundStyle(VellumTheme.inkPrimary)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 16)
                            Spacer()
                        }
                        .padding(24)
                        .frame(maxWidth: 520, minHeight: 280, maxHeight: 360)
                        .vellumCard(cornerRadius: 24, fill: VellumTheme.surfacePrimary)
                        .shadow(color: .black.opacity(0.10), radius: 18, y: 8)
                        .rotation3DEffect(.degrees(isFlipped ? 180 : 0), axis: (x: 0, y: 1, z: 0))
                        .scaleEffect(x: isFlipped ? -1 : 1, y: 1)
                    }
                    .padding(.horizontal)
                    .onTapGesture {
                        withAnimation(.spring(response: 0.42, dampingFraction: 0.8)) {
                            isFlipped.toggle()
                        }
                        VellumTheme.selectionHaptic()
                    }

                    if isFlipped {
                        HStack(spacing: 10) {
                            rateButton(title: "Again", subtitle: "10m", color: VellumTheme.vermilion, quality: 1, card: card)
                            rateButton(title: "Hard", subtitle: "12h", color: VellumTheme.brass, quality: 2, card: card)
                            rateButton(title: "Good", subtitle: "1–3d", color: VellumTheme.sapphire, quality: 3, card: card)
                            rateButton(title: "Easy", subtitle: "4d+", color: VellumTheme.sage, quality: 4, card: card)
                        }
                        .padding(.horizontal)
                    } else {
                        Button {
                            withAnimation(.spring(response: 0.42, dampingFraction: 0.8)) { isFlipped = true }
                        } label: {
                            Text("Show Answer")
                                .font(.headline)
                                .foregroundStyle(.white)
                                .frame(maxWidth: 320)
                                .padding(.vertical, 14)
                                .background(VellumTheme.sapphire, in: Capsule())
                        }
                    }
                    Spacer()
                }
            }
            .padding(.top, 16)
            .background(VellumTheme.appBackground)
            .navigationTitle(deck.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .onAppear {
                let due = store.dueCards(for: deck.id)
                queue = due.isEmpty ? store.cards(for: deck.id) : due
            }
        }
    }

    private func rateButton(title: String, subtitle: String, color: Color, quality: Int, card: Flashcard) -> some View {
        Button {
            store.reviewFlashcard(card.id, quality: quality)
            reviewedCount += 1
            isFlipped = false
            currentIndex += 1
            VellumTheme.lightImpact()
        } label: {
            VStack(spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(subtitle).font(.caption2).opacity(0.85)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(color, in: RoundedRectangle(cornerRadius: 12))
        }
    }
}

struct AutoGenerateDeckSheet: View {
    @ObservedObject var store: StorageManager
    @Environment(\.dismiss) private var dismiss
    @State private var selectedNotebookID: UUID?

    var body: some View {
        NavigationStack {
            List {
                Section("Pick a Notebook to Convert into Flashcards") {
                    ForEach(store.notebooks) { nb in
                        Button {
                            selectedNotebookID = nb.id
                        } label: {
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(nb.title).foregroundStyle(VellumTheme.inkPrimary)
                                    Text("\(nb.pages.count) pages").font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if selectedNotebookID == nb.id {
                                    Image(systemName: "checkmark.circle.fill").foregroundStyle(VellumTheme.sapphire)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Generate Study Deck")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Generate") {
                        guard let nbID = selectedNotebookID,
                              let nb = store.notebooks.first(where: { $0.id == nbID }) else { return }
                        let deck = store.createDeck(
                            title: "\(nb.title) Deck",
                            description: "Auto-generated from notes & OCR",
                            colorHex: nb.coverStyle.primaryHex,
                            notebookID: nb.id
                        )
                        let generated = StudyAIService.shared.generateFlashcards(
                            from: nb.combinedSearchableText,
                            deckID: deck.id,
                            notebookID: nb.id,
                            pageID: nb.pages.first?.id
                        )
                        for card in generated {
                            store.flashcards.append(card)
                        }
                        store.saveNow()
                        VellumTheme.successHaptic()
                        dismiss()
                    }
                    .disabled(selectedNotebookID == nil)
                }
            }
        }
    }
}
