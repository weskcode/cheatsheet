import Observation
import StoreKit
import SwiftUI

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.requestReview) private var requestReview
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    let store: NoteStore
    @State private var isShowingOnboarding = false
    @State private var isShowingTrash = CheatSheetLaunchEnvironment.isStartingInTrash
    @State private var compactPath: [CheatSheetNote.ID] = []
    /// Bound explicitly so the sidebar can never auto-collapse: without a
    /// binding here, NavigationSplitView occasionally drops to `.detailOnly`
    /// on its own (e.g. right after inserting a new note) and the system
    /// "Show Sidebar" command has no state to restore, leaving the sidebar
    /// stuck hidden until the app relaunches.
    @State private var columnVisibility: NavigationSplitViewVisibility = .all
    #if os(iOS)
    @State private var isShowingSettings = false
    @State private var isPresentingPersistenceAlert = false
    #endif

    var body: some View {
        adaptiveContent
            .disabled(store.isPersistenceSuspended)
            #if os(macOS)
            .safeAreaInset(edge: .top, spacing: 0) {
                PersistenceStatusBannerHost(store: store)
            }
            #else
            // A top safe-area banner would sit between the status bar and the
            // nav bar, an unusual spot on iOS -- an alert is the more typical
            // way this class of error surfaces here.
            .modifier(PersistenceAlertModifier(
                store: store,
                isShowingOnboarding: isShowingOnboarding,
                isPresented: $isPresentingPersistenceAlert
            ))
            #endif
            .tint(CheatSheetPalette.blue.color)
            .onChange(of: store.noteRevealCount) {
                isShowingTrash = false
            }
            .onChange(of: scenePhase) { _, newPhase in
                guard newPhase != .active else { return }
                Task {
                    await store.flushPendingChanges()
                }
            }
            .onChange(of: store.shouldRequestReview) { _, shouldRequest in
                guard shouldRequest else { return }
                requestReview()
                store.shouldRequestReview = false
            }
            .task {
                isShowingOnboarding = !hasCompletedOnboarding
                #if os(iOS)
                if !isShowingOnboarding, store.persistenceStatus.isFailure {
                    isPresentingPersistenceAlert = true
                }
                #endif
            }
            .sheet(
                isPresented: $isShowingOnboarding,
                onDismiss: {
                    #if os(iOS)
                    if store.persistenceStatus.isFailure {
                        isPresentingPersistenceAlert = true
                    }
                    #endif
                }
            ) {
                OnboardingView()
                    // Onboarding only marks itself complete when the user taps
                    // Done/Start Writing. Without this, a swipe-to-dismiss on
                    // iOS skips that and onboarding reappears every launch.
                    .interactiveDismissDisabled()
            }
            #if os(iOS)
            .sheet(isPresented: $isShowingSettings) {
                NavigationStack {
                    SettingsView()
                        .navigationTitle("Settings")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Done") { isShowingSettings = false }
                            }
                        }
                }
            }
            #endif
    }

    @ViewBuilder
    private var adaptiveContent: some View {
        #if os(iOS)
        rootContent
            .onChange(of: horizontalSizeClass) { _, newSizeClass in
                if newSizeClass == .compact,
                   let selectedNoteID = store.selectedNoteID,
                   !isShowingTrash || store.note(with: selectedNoteID)?.isArchived == true {
                    compactPath = [selectedNoteID]
                } else {
                    compactPath.removeAll()
                }
            }
        #else
        rootContent
        #endif
    }

    @ViewBuilder
    private var rootContent: some View {
        #if os(iOS)
        if horizontalSizeClass == .compact {
            compactRoot
        } else {
            splitRoot
        }
        #else
        splitRoot
        #endif
    }

    /// Attached inside each navigation container rather than to `rootContent`.
    /// A `.toolbar` applied to a `NavigationStack` itself never installs bar
    /// items, which left the compact iPhone layout with no visible actions.
    @ToolbarContentBuilder
    private var contentToolbar: some ToolbarContent {
        #if os(iOS)
        ContentToolbar(
            isShowingTrash: isShowingTrash,
            selectedNoteIsArchived: !store.selectedNoteIsActive,
            createAction: createNote,
            archiveAction: {
                store.archiveSelectedNote()
                compactPath.removeAll()
            },
            toggleTrashAction: {
                isShowingTrash ? showNotes() : showTrash()
            },
            settingsAction: { isShowingSettings = true }
        )
        #else
        ContentToolbar(
            isShowingTrash: isShowingTrash,
            selectedNoteIsArchived: !store.selectedNoteIsActive,
            createAction: createNote,
            archiveAction: {
                store.archiveSelectedNote()
                compactPath.removeAll()
            },
            toggleTrashAction: {
                isShowingTrash ? showNotes() : showTrash()
            }
        )
        #endif
    }

    private var splitRoot: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            SidebarView(store: store, isShowingTrash: isShowingTrash)
                .navigationSplitViewColumnWidth(min: 220, ideal: 260, max: 320)
        } detail: {
            // On iPad the detail column owns the navigation bar, so the toolbar
            // has to attach here or `.topBarTrailing` items never appear. macOS
            // keeps the toolbar on the split view, where it already renders into
            // the unified window toolbar.
            #if os(iOS)
            splitDetail.toolbar { contentToolbar }
            #else
            splitDetail
            #endif
        }
        .navigationSplitViewStyle(.balanced)
        #if os(macOS)
        .toolbar { contentToolbar }
        #endif
    }

    @ViewBuilder
    private var splitDetail: some View {
        if isShowingTrash {
            trashDetail
        } else if let selectedNoteID = store.selectedNoteID, store.selectedNoteIsActive {
            NoteEditorDetail(store: store, noteID: selectedNoteID)
        } else {
            EmptyStateView {
                showNotes(createNoteIfNeeded: false)
                store.addNote()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    #if os(iOS)
    private var compactRoot: some View {
        NavigationStack(path: $compactPath) {
            CompactNoteListView(
                store: store,
                isShowingTrash: isShowingTrash,
                addAction: createNote
            )
            .navigationDestination(for: CheatSheetNote.ID.self) { noteID in
                compactDestination(for: noteID)
            }
            .toolbar { contentToolbar }
        }
    }
    #endif

    @ViewBuilder
    private var trashDetail: some View {
        if let selectedNote = store.selectedNote, selectedNote.isArchived {
            TrashNoteView(note: selectedNote) {
                showNotes()
            } restoreAction: {
                store.restoreArchivedNote(selectedNote.id)
                showNotes()
            } deleteNowAction: {
                store.permanentlyDeleteArchivedNote(selectedNote.id)
            }
            .padding(AppDesign.contentPadding)
        } else {
            TrashEmptyStateView()
        }
    }

    #if os(iOS)
    @ViewBuilder
    private func compactDestination(for noteID: CheatSheetNote.ID) -> some View {
        if isShowingTrash, let note = store.note(with: noteID), note.isArchived {
            TrashNoteView(note: note, showBackButton: false) {
                showNotes()
            } restoreAction: {
                store.restoreArchivedNote(noteID)
                showNotes()
            } deleteNowAction: {
                store.permanentlyDeleteArchivedNote(noteID)
                compactPath.removeAll()
            }
            .padding(AppDesign.compactContentPadding)
            .navigationTitle(note.displayTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { contentToolbar }
            .onAppear {
                store.selectedNoteID = noteID
            }
        } else if store.activeNoteIDs.contains(noteID) {
            NoteEditorDetail(store: store, noteID: noteID)
                .navigationTitle("")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { contentToolbar }
                .onAppear {
                    store.selectedNoteID = noteID
                }
        } else {
            EmptyStateView {
                createNote()
            }
            .navigationTitle("CheatSheet")
            .toolbar { contentToolbar }
        }
    }
    #endif

    private func createNote() {
        showNotes(createNoteIfNeeded: false)
        let noteID = store.addNote()
        compactPath = [noteID]
    }

    private func showTrash() {
        store.searchText = ""
        store.enterTrash()
        isShowingTrash = true
        compactPath.removeAll()
    }

    private func showNotes(createNoteIfNeeded: Bool = true) {
        store.searchText = ""
        isShowingTrash = false
        store.leaveTrash(createNoteIfNeeded: createNoteIfNeeded)
        compactPath.removeAll()
    }
}

private struct ContentToolbar: ToolbarContent {
    let isShowingTrash: Bool
    let selectedNoteIsArchived: Bool
    let createAction: () -> Void
    let archiveAction: () -> Void
    let toggleTrashAction: () -> Void
    #if os(iOS)
    let settingsAction: () -> Void
    #endif

    var body: some ToolbarContent {
        #if os(iOS)
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                createAction()
            } label: {
                Label("New Note", systemImage: "square.and.pencil")
            }
            .accessibilityLabel("New Note")
            .accessibilityIdentifier("new-note-button")
        }

        ToolbarItemGroup(placement: .secondaryAction) {
            Button {
                toggleTrashAction()
            } label: {
                Label(isShowingTrash ? "Show Notes" : "Show Trash", systemImage: isShowingTrash ? "note.text" : "archivebox")
            }
            .accessibilityIdentifier("toggle-trash-button")

            Button(role: .destructive) {
                archiveAction()
            } label: {
                Label("Move to Trash", systemImage: "trash")
            }
            .disabled(selectedNoteIsArchived)
            .accessibilityIdentifier("move-to-trash-button")

            Button {
                settingsAction()
            } label: {
                Label("Settings", systemImage: "gear")
            }
            .accessibilityIdentifier("settings-button")
        }
        #else
        ToolbarItemGroup(placement: .primaryAction) {
            Button {
                createAction()
            } label: {
                Label("New Note", systemImage: "plus")
            }
            .keyboardShortcut("n")
            .help("New Note")

            Button(role: .destructive) {
                archiveAction()
            } label: {
                Label("Move to Trash", systemImage: "trash")
            }
            .help("Move the selected note to Trash for 30 days")
            .disabled(selectedNoteIsArchived)

            Button {
                toggleTrashAction()
            } label: {
                Label(isShowingTrash ? "Show Notes" : "Show Trash", systemImage: isShowingTrash ? "note.text" : "archivebox")
            }
            .help(isShowingTrash ? "Show Notes" : "Show Trash")
        }
        #endif
    }
}

private struct TrashEmptyStateView: View {
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "archivebox")
                .font(.largeTitle.weight(.semibold))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)

            Text("Trash is empty")
                .font(.title3.weight(.semibold))

            Text("Deleted notes stay here for 30 days.")
                .font(.callout)
        }
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

#if os(iOS)
private struct CompactNoteListView: View {
    @Bindable var store: NoteStore
    let isShowingTrash: Bool
    let addAction: () -> Void

    private var notes: [CheatSheetNote] {
        isShowingTrash ? store.filteredArchivedNotes : store.filteredNotes
    }

    var body: some View {
        Group {
            if notes.isEmpty {
                emptyState
            } else {
                List(notes) { note in
                    NavigationLink(value: note.id) {
                        SidebarNoteRow(note: note)
                    }
                }
                .listStyle(.insetGrouped)
                .accessibilityIdentifier("note-list")
            }
        }
        .navigationTitle(isShowingTrash ? "Trash" : "CheatSheet")
        .searchable(
            text: $store.searchText,
            placement: .navigationBarDrawer(displayMode: .automatic),
            prompt: isShowingTrash ? "Search trash" : "Search notes"
        )
    }

    @ViewBuilder
    private var emptyState: some View {
        if isShowingTrash {
            ContentUnavailableView {
                Label("Trash is empty", systemImage: "archivebox")
            } description: {
                Text("Deleted notes stay here for 30 days.")
            }
        } else {
            ContentUnavailableView {
                Label("No Notes", systemImage: "note.text.badge.plus")
            } description: {
                Text("Create a small checklist or cheat sheet to keep nearby.")
            } actions: {
                Button("Create Note", systemImage: "plus", action: addAction)
                    .glassCompatibleButtonStyle(prominent: true)
            }
        }
    }
}
#endif
