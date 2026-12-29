import SwiftUI

enum SidebarDestination: Hashable {
    case library(LibraryFilter)
    case studyHub
    case settings
}

/// Adaptive root view: multi-column `NavigationSplitView` on iPad and clean tab/stack
/// experience on iPhone.
struct ContentView: View {
    @ObservedObject var store: StorageManager
    @ObservedObject var settings: AppSettings

    @State private var selectedDestination: SidebarDestination? = .library(.all)
    @State private var activeNotebook: Notebook?
    @State private var showSearchSheet = false
    @State private var showNewFolderAlert = false
    @State private var newFolderName = ""
    @State private var showNewTagAlert = false
    @State private var newTagName = ""
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        Group {
            if let openNB = activeNotebook {
                NavigationStack {
                    NoteEditorView(
                        store: store,
                        settings: settings,
                        notebook: openNB,
                        onJumpToNotebook: { targetID, _ in
                            if let found = store.notebooks.first(where: { $0.id == targetID }) {
                                activeNotebook = found
                            }
                        }
                    )
                    .toolbar {
                        ToolbarItem(placement: .navigationBarLeading) {
                            Button {
                                activeNotebook = nil
                            } label: {
                                Label("Library", systemImage: "chevron.left")
                                    .font(.subheadline.weight(.medium))
                            }
                        }
                    }
                }
            } else if sizeClass == .compact {
                // Sleek iPhone Tab Bar
                TabView {
                    NavigationStack {
                        LibraryView(
                            store: store,
                            settings: settings,
                            filter: .all,
                            onOpenNotebook: { activeNotebook = $0 },
                            onOpenStudyHub: {},
                            onOpenSearch: { showSearchSheet = true }
                        )
                    }
                    .tabItem { Label("Library", systemImage: "books.vertical.fill") }

                    NavigationStack {
                        StudyHubView(store: store)
                    }
                    .tabItem { Label("Study", systemImage: "rectangle.stack.fill") }

                    NavigationStack {
                        LibraryView(
                            store: store,
                            settings: settings,
                            filter: .favorites,
                            onOpenNotebook: { activeNotebook = $0 },
                            onOpenStudyHub: {},
                            onOpenSearch: { showSearchSheet = true }
                        )
                    }
                    .tabItem { Label("Favorites", systemImage: "star.fill") }

                    NavigationStack {
                        SettingsView(store: store, settings: settings)
                    }
                    .tabItem { Label("Settings", systemImage: "gearshape.fill") }
                }
            } else {
                // Spacious iPad Multi-Column NavigationSplitView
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
            SearchView(store: store) { nbID, _ in
                if let nb = store.notebooks.first(where: { $0.id == nbID }) {
                    activeNotebook = nb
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

            Section {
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
                Button {
                    showNewFolderAlert = true
                } label: {
                    Label("New Folder", systemImage: "folder.badge.plus")
                        .foregroundStyle(VellumTheme.sapphire)
                }
            } header: {
                Text("Folders")
            }

            Section {
                ForEach(store.tags) { tag in
                    Label {
                        Text("#\(tag.name)")
                    } icon: {
                        Image(systemName: "tag.fill")
                            .foregroundStyle(Color(hexString: tag.colorHex))
                    }
                    .tag(SidebarDestination.library(.tag(tag.id)))
                }
                Button {
                    showNewTagAlert = true
                } label: {
                    Label("New Tag", systemImage: "plus")
                        .foregroundStyle(VellumTheme.brass)
                }
            } header: {
                Text("Tags")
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
                onOpenNotebook: { activeNotebook = $0 },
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
