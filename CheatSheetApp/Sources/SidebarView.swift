import Observation
import SwiftUI

struct SidebarView: View {
    @Bindable var store: NoteStore
    let isShowingTrash: Bool

    var body: some View {
        List(selection: $store.selectedNoteID) {
            if isShowingTrash {
                let notes = store.filteredArchivedNotes
                Section("Trash") {
                    if notes.isEmpty {
                        Text("Trash is empty")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(notes) { note in
                            SidebarNoteRow(note: note)
                                .tag(note.id)
                        }
                    }
                }
            } else {
                Section("Notes") {
                    ForEach(store.filteredNoteIDs, id: \.self) { noteID in
                        StoredNoteRow(store: store, noteID: noteID, isArchived: false)
                            .tag(noteID)
                    }
                }
            }
        }
        .navigationTitle(isShowingTrash ? "Trash" : "CheatSheet")
        .searchable(
            text: $store.searchText,
            placement: .sidebar,
            prompt: isShowingTrash ? "Search trash" : "Search notes"
        )
        .listStyle(.sidebar)
        .accessibilityIdentifier("note-list")
    }
}
