import Foundation
import OSLog
import SwiftData

private let repositoryLogger = Logger(subsystem: "com.wesleykeetch.wesleycheatsheet", category: "Persistence")

public enum CheatSheetNoteRepositoryFactory {
    public static func live() -> any CheatSheetNoteRepository {
        do {
            return try openSwiftDataRepository()
        } catch {
            repositoryLogger.error("Failed to open note storage: \(error.localizedDescription, privacy: .private)")
            return fallbackRepository(
                metadataRepository: try? CheatSheetStoreMetadataRepository.appGroup(),
                legacyRepository: try? UserDefaultsCheatSheetNoteRepository.appGroup(),
                reopen: { try openSwiftDataRepository() }
            )
        }
    }

    private static func openSwiftDataRepository() throws -> SwiftDataCheatSheetNoteRepository {
        SwiftDataCheatSheetNoteRepository(
            container: try SwiftDataCheatSheetNoteRepository.makeDefaultContainer(),
            legacyRepository: try? UserDefaultsCheatSheetNoteRepository.appGroup(),
            widgetSnapshotRepository: try? WidgetNoteSnapshotRepository.appGroup(),
            metadataRepository: try? CheatSheetStoreMetadataRepository.appGroup()
        )
    }

    static func fallbackRepository(
        metadataRepository: CheatSheetStoreMetadataRepository?,
        legacyRepository: (any CheatSheetNoteRepository)?,
        reopen: UnavailableCheatSheetNoteRepository.Reopen?
    ) -> any CheatSheetNoteRepository {
        guard metadataRepository?.hasInitializedSwiftDataStore != true,
              let legacyRepository else {
            return UnavailableCheatSheetNoteRepository(reopen: reopen)
        }

        return legacyRepository
    }
}

// @unchecked: `ModelContainer` itself is `Sendable`; every `ModelContext` used
// here is created fresh per call rather than stored, so no non-Sendable state
// crosses actor boundaries.
public final class SwiftDataCheatSheetNoteRepository: CheatSheetNoteRepository, @unchecked Sendable {
    private let container: ModelContainer
    private let legacyRepository: (any CheatSheetNoteRepository)?
    private let widgetSnapshotRepository: WidgetNoteSnapshotRepository?
    private let metadataRepository: CheatSheetStoreMetadataRepository?

    init(
        container: ModelContainer,
        legacyRepository: (any CheatSheetNoteRepository)? = nil,
        widgetSnapshotRepository: WidgetNoteSnapshotRepository? = nil,
        metadataRepository: CheatSheetStoreMetadataRepository? = nil
    ) {
        self.container = container
        self.legacyRepository = legacyRepository
        self.widgetSnapshotRepository = widgetSnapshotRepository
        self.metadataRepository = metadataRepository
    }

    public func loadNotes() throws -> [CheatSheetNote] {
        let context = ModelContext(container)

        let persistedNotes = try context.fetch(Self.notesDescriptor)
        let notes = persistedNotes.map(\.note)

        guard notes.isEmpty else {
            metadataRepository?.markSwiftDataStoreInitialized()
            return notes
        }

        // Once SwiftData has held authoritative data, an empty fetch means the
        // user intentionally deleted every note. Never re-import stale legacy
        // defaults (or their first-run starter notes) after that point.
        if metadataRepository?.hasInitializedSwiftDataStore == true {
            return []
        }

        if let legacyNotes = try legacyRepository?.loadNotes(), legacyNotes.isEmpty == false {
            try saveNotes(legacyNotes)
            return legacyNotes
        }

        let starterNotes = CheatSheetNote.starterNotes
        try saveNotes(starterNotes)
        return starterNotes
    }

    public func saveNotes(_ notes: [CheatSheetNote]) throws {
        let context = ModelContext(container)
        let notes = Self.uniqueNotesPreservingLastOccurrence(notes)

        let existingNotes = try context.fetch(Self.notesDescriptor)
        var existingNotesByID: [UUID: PersistedCheatSheetNote] = [:]
        var duplicateExistingNotes: [PersistedCheatSheetNote] = []

        for persistedNote in existingNotes {
            if existingNotesByID[persistedNote.id] == nil {
                existingNotesByID[persistedNote.id] = persistedNote
            } else {
                duplicateExistingNotes.append(persistedNote)
            }
        }

        for (index, note) in notes.enumerated() {
            if let persistedNote = existingNotesByID.removeValue(forKey: note.id) {
                // Assigning unchanged values still marks the row dirty, so
                // skip them and write only the notes that changed.
                if !persistedNote.matches(note, sortIndex: index) {
                    persistedNote.update(with: note, sortIndex: index)
                }
            } else {
                context.insert(PersistedCheatSheetNote(note: note, sortIndex: index))
            }
        }

        existingNotesByID.values.forEach(context.delete)
        duplicateExistingNotes.forEach(context.delete)

        if context.hasChanges {
            try context.save()
        }

        // The notes themselves are durably saved at this point. A failure to
        // also update the widget's snapshot is a lesser, best-effort failure
        // that must not be reported to the user as "your note didn't save" --
        // it did -- nor skip marking the store initialized below.
        do {
            try widgetSnapshotRepository?.saveNote(notes.widgetDisplayNote)
        } catch {
            repositoryLogger.error("Failed to update widget snapshot: \(error.localizedDescription, privacy: .private)")
        }

        metadataRepository?.markSwiftDataStoreInitialized()
    }

    private static func uniqueNotesPreservingLastOccurrence(_ notes: [CheatSheetNote]) -> [CheatSheetNote] {
        var seenIDs: Set<CheatSheetNote.ID> = []
        var uniqueNotes: [CheatSheetNote] = []

        for note in notes.reversed() where seenIDs.insert(note.id).inserted {
            uniqueNotes.append(note)
        }

        return uniqueNotes.reversed()
    }

    static func makeInMemoryContainer() throws -> ModelContainer {
        let schema = Schema([PersistedCheatSheetNote.self])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [configuration])
    }

    private static var notesDescriptor: FetchDescriptor<PersistedCheatSheetNote> {
        FetchDescriptor(sortBy: [SortDescriptor(\.sortIndex)])
    }

    static func makeDefaultContainer() throws -> ModelContainer {
        let schema = Schema([PersistedCheatSheetNote.self])
        let configuration = ModelConfiguration(schema: schema, url: try defaultStoreURL())
        return try ModelContainer(for: schema, configurations: [configuration])
    }

    private static func defaultStoreURL() throws -> URL {
        guard let containerURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: cheatSheetAppGroupID) else {
            throw CheatSheetStorageError.appGroupUnavailable(cheatSheetAppGroupID)
        }

        return containerURL.appending(path: "wesleycheatsheet.store")
    }
}
