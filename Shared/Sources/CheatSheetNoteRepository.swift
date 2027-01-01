import Foundation
import OSLog
import Synchronization

private let storageLogger = Logger(subsystem: "com.wesleykeetch.wesleycheatsheet", category: "Persistence")

public protocol CheatSheetNoteRepository: Sendable {
    func loadNotes() throws -> [CheatSheetNote]
    func saveNotes(_ notes: [CheatSheetNote]) throws
}

public enum CheatSheetStorageError: Error, Equatable, LocalizedError {
    case appGroupUnavailable(String)
    case repositoryUnavailable
    case noteEncodingFailed
    case noteDecodingFailed
    case widgetSnapshotDecodingFailed
    case widgetSnapshotEncodingFailed

    public var errorDescription: String? {
        switch self {
        case let .appGroupUnavailable(identifier):
            String(localized: "storageError.appGroupUnavailable", defaultValue: "App Group is unavailable: \(identifier)")
        case .repositoryUnavailable:
            String(localized: "storageError.repositoryUnavailable", defaultValue: "Note storage is unavailable.")
        case .noteEncodingFailed:
            String(localized: "storageError.noteEncodingFailed", defaultValue: "Could not encode notes for storage.")
        case .noteDecodingFailed:
            String(localized: "storageError.noteDecodingFailed", defaultValue: "Stored notes could not be read.")
        case .widgetSnapshotDecodingFailed:
            String(
                localized: "storageError.widgetSnapshotDecodingFailed",
                defaultValue: "The widget note snapshot could not be read."
            )
        case .widgetSnapshotEncodingFailed:
            String(
                localized: "storageError.widgetSnapshotEncodingFailed",
                defaultValue: "Could not encode the widget note snapshot."
            )
        }
    }
}

public enum CheatSheetAppGroup {
    public static func defaults() throws -> UserDefaults {
        guard let defaults = UserDefaults(suiteName: cheatSheetAppGroupID) else {
            throw CheatSheetStorageError.appGroupUnavailable(cheatSheetAppGroupID)
        }

        return defaults
    }
}

// @unchecked: `UserDefaults` is a thread-safe class; this struct's other
// stored property is an immutable `String`.
public struct UserDefaultsCheatSheetNoteRepository: CheatSheetNoteRepository, @unchecked Sendable {
    private let defaults: UserDefaults
    private let notesKey: String

    public init(
        defaults: UserDefaults,
        notesKey: String = "cheatSheet.notes"
    ) {
        self.defaults = defaults
        self.notesKey = notesKey
    }

    public static func appGroup(notesKey: String = "cheatSheet.notes") throws -> UserDefaultsCheatSheetNoteRepository {
        try UserDefaultsCheatSheetNoteRepository(defaults: CheatSheetAppGroup.defaults(), notesKey: notesKey)
    }

    public func loadNotes() throws -> [CheatSheetNote] {
        // No stored payload means a genuine first run, so seed the starter notes.
        guard let data = defaults.data(forKey: notesKey) else {
            return CheatSheetNote.starterNotes
        }

        do {
            return try JSONDecoder().decode([CheatSheetNote].self, from: data)
        } catch {
            // Never fall back to starter notes here: callers treat a successful
            // load as authoritative and would overwrite the stored payload on the
            // next save, permanently discarding recoverable user data.
            throw CheatSheetStorageError.noteDecodingFailed
        }
    }

    public func saveNotes(_ notes: [CheatSheetNote]) throws {
        let data: Data
        do {
            data = try JSONEncoder().encode(notes)
        } catch {
            throw CheatSheetStorageError.noteEncodingFailed
        }

        defaults.set(data, forKey: notesKey)
    }
}

/// Stands in for durable storage that failed to open. Each load tries to open it
/// again. A save never does, so it cannot write over a store nothing has read.
public final class UnavailableCheatSheetNoteRepository: CheatSheetNoteRepository {
    public typealias Reopen = @Sendable () throws -> any CheatSheetNoteRepository

    private let reopen: Reopen?
    private let reopened = Mutex<(any CheatSheetNoteRepository)?>(nil)

    public init(reopen: Reopen? = nil) {
        self.reopen = reopen
    }

    public func loadNotes() throws -> [CheatSheetNote] {
        if let repository = reopened.withLock({ $0 }) {
            return try repository.loadNotes()
        }

        guard let reopen else {
            throw CheatSheetStorageError.repositoryUnavailable
        }

        let repository: any CheatSheetNoteRepository
        do {
            repository = try reopen()
        } catch {
            storageLogger.error("Failed to reopen note storage: \(error.localizedDescription, privacy: .private)")
            throw CheatSheetStorageError.repositoryUnavailable
        }

        let notes = try repository.loadNotes()
        reopened.withLock { $0 = repository }
        return notes
    }

    public func saveNotes(_ notes: [CheatSheetNote]) throws {
        guard let repository = reopened.withLock({ $0 }) else {
            throw CheatSheetStorageError.repositoryUnavailable
        }

        try repository.saveNotes(notes)
    }
}

// @unchecked: same reasoning as `UserDefaultsCheatSheetNoteRepository` above.
public struct WidgetNoteSnapshotRepository: @unchecked Sendable {
    private let defaults: UserDefaults
    private let noteKey: String

    public init(
        defaults: UserDefaults,
        noteKey: String = "cheatSheet.widgetNote"
    ) {
        self.defaults = defaults
        self.noteKey = noteKey
    }

    public static func appGroup(noteKey: String = "cheatSheet.widgetNote") throws -> WidgetNoteSnapshotRepository {
        try WidgetNoteSnapshotRepository(defaults: CheatSheetAppGroup.defaults(), noteKey: noteKey)
    }

    public func loadNote() throws -> CheatSheetNote? {
        guard let data = defaults.data(forKey: noteKey) else { return nil }
        do {
            return try JSONDecoder().decode(CheatSheetNote.self, from: data)
        } catch {
            throw CheatSheetStorageError.widgetSnapshotDecodingFailed
        }
    }

    public func saveNote(_ note: CheatSheetNote?) throws {
        guard let note else {
            if defaults.object(forKey: noteKey) != nil {
                defaults.removeObject(forKey: noteKey)
            }
            return
        }

        let data: Data
        do {
            // Sorted keys give the same bytes for the same note, so the
            // unchanged check below is reliable.
            let encoder = JSONEncoder()
            encoder.outputFormatting = .sortedKeys
            data = try encoder.encode(note)
        } catch {
            throw CheatSheetStorageError.widgetSnapshotEncodingFailed
        }

        // Each App Group write is a cross-process call; skip unchanged snapshots.
        guard defaults.data(forKey: noteKey) != data else { return }
        defaults.set(data, forKey: noteKey)
    }
}

// @unchecked: same reasoning as `UserDefaultsCheatSheetNoteRepository` above.
public struct CheatSheetStoreMetadataRepository: @unchecked Sendable {
    private let defaults: UserDefaults
    private let initializedKey: String

    public init(
        defaults: UserDefaults,
        initializedKey: String = "cheatSheet.hasInitializedSwiftDataStore"
    ) {
        self.defaults = defaults
        self.initializedKey = initializedKey
    }

    public static func appGroup(
        initializedKey: String = "cheatSheet.hasInitializedSwiftDataStore"
    ) throws -> CheatSheetStoreMetadataRepository {
        try CheatSheetStoreMetadataRepository(
            defaults: CheatSheetAppGroup.defaults(),
            initializedKey: initializedKey
        )
    }

    public var hasInitializedSwiftDataStore: Bool {
        defaults.bool(forKey: initializedKey)
    }

    public func markSwiftDataStoreInitialized() {
        guard !hasInitializedSwiftDataStore else { return }
        defaults.set(true, forKey: initializedKey)
    }
}
