import SwiftUI

/// Blazing-fast global search across notebook titles, OCR-indexed handwriting,
/// typed text boxes, comments, audio transcripts, and flashcards.
struct SearchView: View {
    @ObservedObject var store: StorageManager
    var onJumpTo: (UUID, UUID?) -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var query = ""
    @State private var isIndexingAll = false
    @State private var indexStatus = ""

    private var hits: [SearchHit] {
        store.search(query: query)
    }

    var body: some View {
        NavigationStack {
            List {
                if !indexStatus.isEmpty {
                    Text(indexStatus)
                        .font(.caption)
                        .foregroundStyle(VellumTheme.sage)
                }

                if query.trimmingCharacters(in: .whitespaces).isEmpty {
                    Section("Handwriting OCR Index") {
                        Button {
                            Task { await reindexAllPages() }
                        } label: {
                            HStack {
                                Image(systemName: "text.viewfinder")
                                    .foregroundStyle(VellumTheme.sapphire)
                                Text(isIndexingAll ? "Indexing handwritten pages…" : "Run On-Device OCR Index on All Notes")
                                Spacer()
                                if isIndexingAll { ProgressView().controlSize(.small) }
                            }
                        }
                        .disabled(isIndexingAll)
                    }
                    Section("Recent Notebooks") {
                        ForEach(store.notebooks.sorted { $0.lastOpenedAt > $1.lastOpenedAt }.prefix(5)) { nb in
                            Button {
                                dismiss()
                                onJumpTo(nb.id, nb.pages.first?.id)
                            } label: {
                                Label(nb.title, systemImage: "book.closed")
                                    .foregroundStyle(VellumTheme.inkPrimary)
                            }
                        }
                    }
                } else if hits.isEmpty {
                    Text("No matches found for \"\(query)\". Try running the OCR index for handwritten ink.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 20)
                } else {
                    Section("\(hits.count) Matches") {
                        ForEach(hits) { hit in
                            Button {
                                dismiss()
                                onJumpTo(hit.notebookID, hit.pageID)
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(hit.notebookTitle)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(VellumTheme.inkPrimary)
                                        Spacer()
                                        Text(hit.sourceLabel)
                                            .font(.system(size: 10, weight: .bold))
                                            .foregroundStyle(VellumTheme.sapphire)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(VellumTheme.sapphire.opacity(0.12), in: Capsule())
                                    }
                                    Text(hit.snippet)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                    if let p = hit.pageNumber {
                                        Text("Page \(p)")
                                            .font(.caption2)
                                            .foregroundStyle(VellumTheme.inkTertiary)
                                    }
                                }
                                .padding(.vertical, 3)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Global Search")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, prompt: "Search handwriting, typed text, transcripts…")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }

    private func reindexAllPages() async {
        isIndexingAll = true
        var updatedCount = 0
        for nbIdx in store.notebooks.indices {
            let orient = store.notebooks[nbIdx].orientation
            for pIdx in store.notebooks[nbIdx].pages.indices {
                let page = store.notebooks[nbIdx].pages[pIdx]
                if !page.strokes.isEmpty {
                    let text = await HandwritingOCRService.shared.indexPage(page, orientation: orient)
                    store.notebooks[nbIdx].pages[pIdx].ocrText = text
                    updatedCount += 1
                }
            }
        }
        store.saveNow()
        indexStatus = "Indexed \(updatedCount) handwritten page\(updatedCount == 1 ? "" : "s") on device."
        isIndexingAll = false
        VellumTheme.successHaptic()
    }
}
