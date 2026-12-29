import SwiftUI

/// Reads its own note, so an edit updates this row and not the whole list.
struct StoredNoteRow: View {
    let store: NoteStore
    let noteID: CheatSheetNote.ID
    let isArchived: Bool
    @State private var lastShown = LastShownNote()

    var body: some View {
        // Always one view: with an optional row, List builds every row to count them.
        SidebarNoteRow(note: shownNote)
    }

    /// A row that leaves the list keeps its last look instead of the note's new state.
    private var shownNote: CheatSheetNote {
        if let note = store.note(with: noteID), note.isArchived == isArchived {
            lastShown.note = note
        }
        return lastShown.note ?? CheatSheetNote(title: "", body: "")
    }
}

private final class LastShownNote {
    var note: CheatSheetNote?
}

struct SidebarNoteRow: View {
    let note: CheatSheetNote

    var body: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(Color(hex: note.tintHex))
                .frame(width: 10, height: 10)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(note.displayTitle)
                        .font(.callout)
                        .lineLimit(1)

                    if note.isArchived {
                        Image(systemName: "archivebox.fill")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .accessibilityLabel("In Trash")
                    } else if note.isPinned {
                        Image(systemName: "pin.fill")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .accessibilityLabel("Pinned")
                    }
                }

                Text(note.isArchived ? note.trashStatusText : note.previewLine)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 6)
    }
}
