import SwiftUI

enum SidebarDestination: Hashable {
    case library(LibraryFilter)
    case studyHub
    case settings
}

struct OpenNotebookRequest: Identifiable, Equatable {
    let id = UUID()
    let notebook: Notebook
    let pageID: UUID?
}

/// Adaptive root view: spacious iPad multi-column `NavigationSplitView` + sleek iPhone `TabView`,
/// with working deep-link page jumps from Search & Hyperlinks and working Study Hub routing.
struct ContentView: View {
    @ObservedObject var store: StorageManager
    @ObservedObject var settings: AppSettings

    @State private var selectedDestination: SidebarDestination? = .library(.all)
    @State private var selectedPhoneTab: Int = 0
    @State private var openRequest: OpenNotebookRequest?
    @State private var showSearchSheet = false
    @State private var showNewFolderAlert = false
    @State private var newFolderName = ""
    @State private var showNewTagAlert = false
    @State private var newTagName = ""
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        Group {
            if let req = openRequest {
                NavigationStack {
                    NoteEditorView(
                        store: store,
                        settings: settings,
                        notebook: store.notebooks.first(where: { $0.id == req.notebook.id }) ?? req.notebook,
                        initialPageID: req.pageID,
                        onJumpToNotebook: { targetID, targetPageID in
                            if let found = store.notebooks.first(where: { $0.id == targetID }) {
                                openRequest = OpenNotebookRequest(notebook: found, pageID: targetPageID)
                            }
                        }
                    )
                    .id(req.id)
                    .toolbar {
                        ToolbarItem(placement: .navigationBarLeading) {
                            Button {
                                withAnimation(VellumTheme.quickSpring) {
                                    openRequest = nil
                                }
                            } label: {
                                Label("Library", systemImage: "chevron.left")
                                    .font(.subheadline.weight(.medium))
                            }
                        }
                    }
                }
                .transition(.opacity)
            } else if sizeClass == .compact {
                TabView(selection: $selectedPhoneTab) {
                    NavigationStack {
                        LibraryView(
                            store: store,
                            settings: settings,
                            filter: .all,
                            onOpenNotebook: { nb, pID in openRequest = OpenNotebookRequest(notebook: nb, pageID: pID) },
                            onSelectFolder: { _ in },
                            onOpenStudyHub: { selectedPhoneTab = 1 },
                            onOpenSearch: { showSearchSheet = true }
                        )
                    }
                    .tag(0)
                    .tabItem { Label("Library", systemImage: "books.vertical.fill") }

                    NavigationStack {
                        StudyHubView(store: store)
                    }
                    .tag(1)
                    .tabItem { Label("Study", systemImage: "rectangle.stack.fill") }

                    NavigationStack {
                        LibraryView(
                            store: store,
                            settings: settings,
                            filter: .favorites,
                            onOpenNotebook: { nb, pID in openRequest = OpenNotebookRequest(notebook: nb, pageID: pID) },
                            onSelectFolder: { _ in },
                            onOpenStudyHub: { selectedPhoneTab = 1 },
                            onOpenSearch: { showSearchSheet = true }
                        )
                    }
                    .tag(2)
                    .tabItem { Label("Favorites", systemImage: "star.fill") }

                    NavigationStack {
                        SettingsView(store: store, settings: settings)
                    }
                    .tag(3)
                    .tabItem { Label("Settings", systemImage: "gearshape.fill") }
                }
            } else {
                NavigationSplitView {
                    sidebarContent
                        .navigationTitle("Vellum")
                } detail: {
                    NavigationStack {
                        detailContent
                    }
                }
            }
        }
        .sheet(isPresented: $showSearchSheet) {
            SearchView(store: store) { nbID, pageID in
                if let nb = store.notebooks.first(where: { $0.id == nbID }) {
                    openRequest = OpenNotebookRequest(notebook: nb, pageID: pageID)
                }
            }
        }
        .alert("New Folder", isPresented: $showNewFolderAlert) {
            TextField("Folder name", text: $newFolderName)
            Button("Create") {
                if !newFolderName.trimmingCharacters(in: .whitespaces).isEmpty {
                    _ = store.createFolder(name: newFolderName.trimmingCharacters(in: .whitespaces))
                }
                newFolderName = ""
            }
            Button("Cancel", role: .cancel) { newFolderName = "" }
        }
        .alert("New Tag", isPresented: $showNewTagAlert) {
            TextField("Tag name", text: $newTagName)
            Button("Create") {
                if !newTagName.trimmingCharacters(in: .whitespaces).isEmpty {
                    _ = store.createTag(name: newTagName.trimmingCharacters(in: .whitespaces))
                }
                newTagName = ""
            }
            Button("Cancel", role: .cancel) { newTagName = "" }
        }
    }

    private var sidebarContent: some View {
        List(selection: $selectedDestination) {
            Section("Workspace") {
                Label("All Notes", systemImage: "books.vertical")
                    .badge(store.notebooks.count)
                    .tag(SidebarDestination.library(.all))
                Label("Favorites", systemImage: "star")
                    .badge(store.notebooks.filter(\.isFavorite).count)
                    .tag(SidebarDestination.library(.favorites))
                Label("Recents", systemImage: "clock")
                    .tag(SidebarDestination.library(.recents))
                Label("Whiteboards", systemImage: "infinity")
                    .tag(SidebarDestination.library(.whiteboards))
                Label("PDFs & Docs", systemImage: "doc.richtext")
                    .tag(SidebarDestination.library(.pdfs))
            }

            Section("Study") {
                Label("Flashcards & Recall", systemImage: "rectangle.stack")
                    .badge(store.dueCards().count)
                    .tag(SidebarDestination.studyHub)
            }

            Section("Folders") {
                ForEach(store.folders) { folder in
                    Label {
                        Text(folder.name)
                    } icon: {
                        Image(systemName: folder.iconName)
                            .foregroundStyle(Color(hexString: folder.colorHex))
                    }
                    .tag(SidebarDestination.library(.folder(folder.id)))
                    .swipeActions {
                        Button(role: .destructive) { store.deleteFolder(folder) } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                }
                Button { showNewFolderAlert = true } label: {
                    Label("New Folder", systemImage: "folder.badge.plus").foregroundStyle(VellumTheme.sapphire)
                }
            }

            Section("Tags") {
                ForEach(store.tags) { tag in
                    Label {
                        Text("#\(tag.name)")
                    } icon: {
                        Image(systemName: "tag.fill")
                            .foregroundStyle(Color(hexString: tag.colorHex))
                    }
                    .tag(SidebarDestination.library(.tag(tag.id)))
                }
                Button { showNewTagAlert = true } label: {
                    Label("New Tag", systemImage: "plus").foregroundStyle(VellumTheme.brass)
                }
            }

            Section {
                Label("Settings", systemImage: "gearshape")
                    .tag(SidebarDestination.settings)
            }
        }
        .listStyle(.sidebar)
    }

    @ViewBuilder
    private var detailContent: some View {
        switch selectedDestination ?? .library(.all) {
        case .library(let filter):
            LibraryView(
                store: store,
                settings: settings,
                filter: filter,
                onOpenNotebook: { nb, pID in openRequest = OpenNotebookRequest(notebook: nb, pageID: pID) },
                onSelectFolder: { fid in selectedDestination = .library(.folder(fid)) },
                onOpenStudyHub: { selectedDestination = .studyHub },
                onOpenSearch: { showSearchSheet = true }
            )
        case .studyHub:
            StudyHubView(store: store)
        case .settings:
            SettingsView(store: store, settings: settings)
        }
    }
}
