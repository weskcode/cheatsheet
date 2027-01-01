import Foundation
import SwiftData
import Synchronization
import Testing

struct NoteRepositoryTests {
    @Test func appGroupIdentifierMatchesCurrentPlatform() {
        #if os(iOS)
        #expect(cheatSheetAppGroupID == "group.com.wesleykeetch.wesleycheatsheet")
        #else
        #expect(cheatSheetAppGroupID == "HD39MR492X.com.wesleykeetch.wesleycheatsheet")
        #endif
    }

    @Test func loadsStarterNotesWhenNoDataExists() throws {
        let suite = "CheatSheetTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let sut = UserDefaultsCheatSheetNoteRepository(defaults: defaults)

        #expect(try sut.loadNotes() == CheatSheetNote.starterNotes)
    }

    @Test func savesAndLoadsNotesFromInjectedDefaults() throws {
        let suite = "CheatSheetTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let sut = UserDefaultsCheatSheetNoteRepository(defaults: defaults)
        let notes = [
            CheatSheetNote(
                id: UUID(uuidString: "00000000-0000-0000-0000-000000000001") ?? UUID(),
                title: "Build",
                body: "- xcodebuild",
                tintHex: CheatSheetPalette.mint.rawValue,
                isPinned: true,
                updatedAt: Date(timeIntervalSince1970: 10),
                archivedAt: Date(timeIntervalSince1970: 20)
            )
        ]

        try sut.saveNotes(notes)

        #expect(try sut.loadNotes() == notes)
    }

    @Test func savedEmptyNotesLoadsAsEmptyCollection() throws {
        let suite = "CheatSheetTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let sut = UserDefaultsCheatSheetNoteRepository(defaults: defaults)

        try sut.saveNotes([])

        #expect(try sut.loadNotes().isEmpty)
    }

    @Test func invalidStoredDataThrowsInsteadOfMaskingCorruption() throws {
        let suite = "CheatSheetTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let sut = UserDefaultsCheatSheetNoteRepository(defaults: defaults)
        defaults.set(Data("not-json".utf8), forKey: "cheatSheet.notes")

        // Returning starter notes here would look like a successful load, and the
        // next save would overwrite the still-recoverable stored payload.
        #expect(throws: CheatSheetStorageError.noteDecodingFailed) {
            try sut.loadNotes()
        }
    }

    @Test func missingStoredDataStillSeedsStarterNotes() throws {
        let suite = "CheatSheetTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let sut = UserDefaultsCheatSheetNoteRepository(defaults: defaults)

        #expect(try sut.loadNotes() == CheatSheetNote.starterNotes)
    }

    @Test func malformedTintHexNormalizesToDefaultBlue() throws {
        let note = CheatSheetNote(title: "Invalid Tint", body: "- test", tintHex: "not-a-color")
        let encoded = try JSONEncoder().encode(note)
        let decoded = try JSONDecoder().decode(CheatSheetNote.self, from: encoded)

        #expect(note.tintHex == CheatSheetPalette.blue.rawValue)
        #expect(decoded.tintHex == CheatSheetPalette.blue.rawValue)
        #expect(CheatSheetPalette.normalizedHex(" #45c7c4 ") == CheatSheetPalette.cyan.rawValue)
    }

    @Test func widgetSnapshotCanRepresentNoActiveNote() throws {
        let suite = "CheatSheetTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let sut = WidgetNoteSnapshotRepository(defaults: defaults)
        let note = CheatSheetNote(title: "Pinned", body: "- show in widget", isPinned: true)

        try sut.saveNote(note)
        #expect(try sut.loadNote()?.title == "Pinned")

        try sut.saveNote(nil)
        #expect(try sut.loadNote() == nil)
    }

    @Test func widgetSnapshotReportsCorruptedPayload() throws {
        let suite = "CheatSheetTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let noteKey = "test.widget.snapshot"
        let sut = WidgetNoteSnapshotRepository(defaults: defaults, noteKey: noteKey)
        defaults.set(Data("not-json".utf8), forKey: noteKey)

        #expect(throws: CheatSheetStorageError.widgetSnapshotDecodingFailed) {
            try sut.loadNote()
        }
    }

    @Test func swiftDataRepositorySavesAndLoadsNotesInOrder() throws {
        let container = try SwiftDataCheatSheetNoteRepository.makeInMemoryContainer()
        let sut = SwiftDataCheatSheetNoteRepository(container: container)
        let notes = [
            CheatSheetNote(
                id: try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000101")),
                title: "First",
                body: "- first",
                tintHex: CheatSheetPalette.blue.rawValue,
                updatedAt: Date(timeIntervalSince1970: 1)
            ),
            CheatSheetNote(
                id: try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000102")),
                title: "Second",
                body: "- second",
                tintHex: CheatSheetPalette.mint.rawValue,
                isPinned: true,
                updatedAt: Date(timeIntervalSince1970: 2),
                archivedAt: Date(timeIntervalSince1970: 3)
            )
        ]

        try sut.saveNotes(notes)

        #expect(try sut.loadNotes() == notes)
    }

    @Test func swiftDataRepositoryMigratesLegacyNotesWhenStoreIsEmpty() throws {
        let container = try SwiftDataCheatSheetNoteRepository.makeInMemoryContainer()
        let suite = "CheatSheetTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let legacy = SpyLegacyRepository(
            notes: [
                CheatSheetNote(
                    id: try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000201")),
                    title: "Legacy",
                    body: "- migrate",
                    isPinned: true,
                    updatedAt: Date(timeIntervalSince1970: 3)
                )
            ]
        )
        let metadataRepository = CheatSheetStoreMetadataRepository(defaults: defaults)
        let sut = SwiftDataCheatSheetNoteRepository(
            container: container,
            legacyRepository: legacy,
            metadataRepository: metadataRepository
        )

        let migratedNotes = try sut.loadNotes()

        #expect(migratedNotes == legacy.notes)
        #expect(try sut.loadNotes() == legacy.notes)
        #expect(metadataRepository.hasInitializedSwiftDataStore)
    }

    @Test func swiftDataRepositoryKeepsEmptyStoreEmptyAfterInitialization() throws {
        let container = try SwiftDataCheatSheetNoteRepository.makeInMemoryContainer()
        let suite = "CheatSheetTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let metadataRepository = CheatSheetStoreMetadataRepository(defaults: defaults)
        let sut = SwiftDataCheatSheetNoteRepository(
            container: container,
            legacyRepository: EmptyLegacyRepository(),
            metadataRepository: metadataRepository
        )

        try sut.saveNotes([])

        #expect(metadataRepository.hasInitializedSwiftDataStore)
        #expect(try sut.loadNotes().isEmpty)
    }

    @Test func swiftDataRepositoryDoesNotRestoreStaleLegacyNotesAfterDeletingEverything() throws {
        let container = try SwiftDataCheatSheetNoteRepository.makeInMemoryContainer()
        let suite = "CheatSheetTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let legacyNotes = [CheatSheetNote(title: "Legacy", body: "- retained copy")]
        let metadataRepository = CheatSheetStoreMetadataRepository(defaults: defaults)
        let sut = SwiftDataCheatSheetNoteRepository(
            container: container,
            legacyRepository: SpyLegacyRepository(notes: legacyNotes),
            metadataRepository: metadataRepository
        )

        #expect(try sut.loadNotes() == legacyNotes)
        try sut.saveNotes([])

        #expect(metadataRepository.hasInitializedSwiftDataStore)
        #expect(try sut.loadNotes().isEmpty)
    }

    @Test func initializedEmptySwiftDataStoreIgnoresLegacyFirstRunStarterNotes() throws {
        let container = try SwiftDataCheatSheetNoteRepository.makeInMemoryContainer()
        let suite = "CheatSheetTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let legacyRepository = UserDefaultsCheatSheetNoteRepository(defaults: defaults)
        let metadataRepository = CheatSheetStoreMetadataRepository(defaults: defaults)
        let sut = SwiftDataCheatSheetNoteRepository(
            container: container,
            legacyRepository: legacyRepository,
            metadataRepository: metadataRepository
        )

        try sut.saveNotes([])

        #expect(try legacyRepository.loadNotes() == CheatSheetNote.starterNotes)
        #expect(try sut.loadNotes().isEmpty)
    }

    @Test func factoryRefusesStaleLegacyFallbackAfterSwiftDataInitialization() throws {
        let suite = "CheatSheetTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let metadataRepository = CheatSheetStoreMetadataRepository(defaults: defaults)
        metadataRepository.markSwiftDataStoreInitialized()
        let legacy = SpyLegacyRepository(notes: [
            CheatSheetNote(title: "Stale Legacy Note", body: "- old")
        ])

        let repository = CheatSheetNoteRepositoryFactory.fallbackRepository(
            metadataRepository: metadataRepository,
            legacyRepository: legacy,
            reopen: nil
        )

        #expect(repository is UnavailableCheatSheetNoteRepository)
        #expect(throws: CheatSheetStorageError.repositoryUnavailable) {
            try repository.loadNotes()
        }
    }

    @Test func factoryPassesReopenToTheUnavailableRepository() throws {
        let suite = "CheatSheetTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let metadataRepository = CheatSheetStoreMetadataRepository(defaults: defaults)
        metadataRepository.markSwiftDataStoreInitialized()
        let reopenedNotes = [CheatSheetNote(title: "Current", body: "- new")]
        let reopened = SpyLegacyRepository(notes: reopenedNotes)

        let repository = CheatSheetNoteRepositoryFactory.fallbackRepository(
            metadataRepository: metadataRepository,
            legacyRepository: SpyLegacyRepository(notes: [CheatSheetNote(title: "Stale", body: "- old")]),
            reopen: { reopened }
        )

        #expect(try repository.loadNotes() == reopenedNotes)
    }

    @Test func factoryAllowsLegacyFallbackBeforeSwiftDataInitialization() throws {
        let suite = "CheatSheetTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let metadataRepository = CheatSheetStoreMetadataRepository(defaults: defaults)
        let legacyNotes = [CheatSheetNote(title: "Legacy Note", body: "- migrate")]
        let legacy = SpyLegacyRepository(notes: legacyNotes)

        let repository = CheatSheetNoteRepositoryFactory.fallbackRepository(
            metadataRepository: metadataRepository,
            legacyRepository: legacy,
            reopen: nil
        )

        #expect(try repository.loadNotes() == legacyNotes)
    }

    @Test func unavailableRepositoryReopensOnALaterLoad() throws {
        let notes = [CheatSheetNote(title: "Back", body: "- again")]
        let durable = SpyLegacyRepository(notes: notes)
        let isStoreAvailable = Mutex(false)
        let sut = UnavailableCheatSheetNoteRepository(reopen: {
            guard isStoreAvailable.withLock({ $0 }) else { throw CheatSheetStorageError.repositoryUnavailable }
            return durable
        })

        #expect(throws: CheatSheetStorageError.repositoryUnavailable) { try sut.loadNotes() }

        isStoreAvailable.withLock { $0 = true }

        #expect(throws: CheatSheetStorageError.repositoryUnavailable) { try sut.saveNotes([]) }
        #expect(durable.savedNotes.isEmpty)
        #expect(try sut.loadNotes() == notes)

        try sut.saveNotes(notes)

        #expect(durable.savedNotes.count == 1)
    }

    @Test func swiftDataRepositorySavesWidgetSnapshotWithoutMirroringFullLegacyNotes() throws {
        let container = try SwiftDataCheatSheetNoteRepository.makeInMemoryContainer()
        let legacy = SpyLegacyRepository(notes: [])
        let suite = "CheatSheetTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let widgetSnapshotRepository = WidgetNoteSnapshotRepository(defaults: defaults)
        let sut = SwiftDataCheatSheetNoteRepository(
            container: container,
            legacyRepository: legacy,
            widgetSnapshotRepository: widgetSnapshotRepository
        )
        let notes = [
            CheatSheetNote(
                id: try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000301")),
                title: "Mirror",
                body: "- mirror",
                updatedAt: Date(timeIntervalSince1970: 4)
            )
        ]

        try sut.saveNotes(notes)

        #expect(try widgetSnapshotRepository.loadNote() == notes[0])
        #expect(legacy.savedNotes.isEmpty)
    }

    @Test func persistedNoteMatchesOnlyIdenticalContentAndOrder() throws {
        let note = CheatSheetNote(
            id: try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000b01")),
            title: "Match",
            body: "- match",
            updatedAt: Date(timeIntervalSince1970: 5)
        )
        let persisted = PersistedCheatSheetNote(note: note, sortIndex: 2)
        var edited = note
        edited.body = "- changed"

        var reencoded = note
        reencoded.body = "- caf\u{E9}"
        let precomposed = PersistedCheatSheetNote(note: reencoded, sortIndex: 2)
        var decomposed = reencoded
        decomposed.body = "- cafe\u{301}"
        var reencodedTitle = note
        reencodedTitle.title = "Caf\u{E9}"
        let precomposedTitle = PersistedCheatSheetNote(note: reencodedTitle, sortIndex: 2)
        var decomposedTitle = reencodedTitle
        decomposedTitle.title = "Cafe\u{301}"

        #expect(persisted.matches(note, sortIndex: 2))
        #expect(persisted.matches(note, sortIndex: 3) == false)
        #expect(persisted.matches(edited, sortIndex: 2) == false)
        #expect(precomposed.matches(decomposed, sortIndex: 2) == false)
        #expect(precomposedTitle.matches(decomposedTitle, sortIndex: 2) == false)
    }

    @Test(arguments: PersistedNoteField.allCases)
    func persistedNoteDetectsEachChangedField(_ field: PersistedNoteField) throws {
        let note = CheatSheetNote(
            id: try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000b02")),
            title: "Field",
            body: "- field",
            updatedAt: Date(timeIntervalSince1970: 12)
        )
        let persisted = PersistedCheatSheetNote(note: note, sortIndex: 0)
        var edited = note

        switch field {
        case .id: edited.id = UUID()
        case .title: edited.title = "Changed"
        case .body: edited.body = "- changed"
        case .tintHex: edited.tintHex = CheatSheetPalette.rose.rawValue
        case .fontStyle: edited.fontStyle = .serif
        case .missingFontStyle: edited.fontStyleRawValue = nil
        case .isPinned: edited.isPinned = true
        case .updatedAt: edited.updatedAt = Date(timeIntervalSince1970: 13)
        case .archivedAt: edited.archivedAt = Date(timeIntervalSince1970: 14)
        }

        #expect(persisted.matches(note, sortIndex: 0))
        #expect(persisted.matches(edited, sortIndex: 0) == false)
    }

    @Test func swiftDataRepositorySavesUnchangedNotesWithoutError() throws {
        let container = try SwiftDataCheatSheetNoteRepository.makeInMemoryContainer()
        let sut = SwiftDataCheatSheetNoteRepository(container: container)
        let notes = [
            CheatSheetNote(title: "One", body: "- one", updatedAt: Date(timeIntervalSince1970: 6)),
            CheatSheetNote(title: "Two", body: "- two", updatedAt: Date(timeIntervalSince1970: 7))
        ]

        try sut.saveNotes(notes)
        try sut.saveNotes(notes)
        var edited = notes
        edited[1].body = "- two edited"
        try sut.saveNotes(edited)

        #expect(try sut.loadNotes() == edited)
    }

    @Test func swiftDataRepositoryPersistsReorderInsertAndDeleteOnlyChanges() throws {
        let container = try SwiftDataCheatSheetNoteRepository.makeInMemoryContainer()
        let sut = SwiftDataCheatSheetNoteRepository(container: container)
        let first = CheatSheetNote(title: "First", body: "- first", updatedAt: Date(timeIntervalSince1970: 9))
        let second = CheatSheetNote(title: "Second", body: "- second", updatedAt: Date(timeIntervalSince1970: 10))
        let third = CheatSheetNote(title: "Third", body: "- third", updatedAt: Date(timeIntervalSince1970: 11))
        try sut.saveNotes([first, second])

        try sut.saveNotes([second, first])
        #expect(try sut.loadNotes() == [second, first])

        try sut.saveNotes([second, first, third])
        #expect(try sut.loadNotes() == [second, first, third])

        try sut.saveNotes([second, third])
        #expect(try sut.loadNotes() == [second, third])
    }

    @Test func widgetSnapshotSkipsWriteWhenUnchanged() throws {
        let suite = "CheatSheetTests-\(UUID().uuidString)"
        let defaults = try #require(WriteCountingDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let sut = WidgetNoteSnapshotRepository(defaults: defaults)
        let note = CheatSheetNote(title: "Widget", body: "- widget", updatedAt: Date(timeIntervalSince1970: 8))

        try sut.saveNote(note)
        let writesAfterFirstSave = defaults.writeCount
        try sut.saveNote(note)

        #expect(writesAfterFirstSave > 0)
        #expect(defaults.writeCount == writesAfterFirstSave)
        #expect(try sut.loadNote() == note)
    }

    @Test func emptyWidgetSnapshotIsNotRemovedRepeatedly() throws {
        let suite = "CheatSheetTests-\(UUID().uuidString)"
        let defaults = try #require(WriteCountingDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let sut = WidgetNoteSnapshotRepository(defaults: defaults)
        try sut.saveNote(CheatSheetNote(title: "Widget", body: "- widget", updatedAt: Date(timeIntervalSince1970: 15)))

        try sut.saveNote(nil)
        let writesAfterFirstClear = defaults.writeCount
        try sut.saveNote(nil)

        #expect(try sut.loadNote() == nil)
        #expect(defaults.writeCount == writesAfterFirstClear)
    }

    @Test func storeInitializedFlagIsWrittenOnce() throws {
        let suite = "CheatSheetTests-\(UUID().uuidString)"
        let defaults = try #require(WriteCountingDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let sut = CheatSheetStoreMetadataRepository(defaults: defaults)

        sut.markSwiftDataStoreInitialized()
        let writesAfterFirstMark = defaults.writeCount
        sut.markSwiftDataStoreInitialized()

        #expect(sut.hasInitializedSwiftDataStore)
        #expect(defaults.writeCount == writesAfterFirstMark)
    }

    @Test func swiftDataRepositoryUpdatesReordersAndDeletesNotesByID() throws {
        let container = try SwiftDataCheatSheetNoteRepository.makeInMemoryContainer()
        let sut = SwiftDataCheatSheetNoteRepository(container: container)
        let firstID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000401"))
        let secondID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000402"))
        let originalNotes = [
            CheatSheetNote(
                id: firstID,
                title: "First",
                body: "- first",
                updatedAt: Date(timeIntervalSince1970: 1)
            ),
            CheatSheetNote(
                id: secondID,
                title: "Second",
                body: "- second",
                updatedAt: Date(timeIntervalSince1970: 2)
            )
        ]
        let updatedNotes = [
            CheatSheetNote(
                id: secondID,
                title: "Updated Second",
                body: "- updated",
                tintHex: CheatSheetPalette.mint.rawValue,
                isPinned: true,
                updatedAt: Date(timeIntervalSince1970: 3)
            )
        ]

        try sut.saveNotes(originalNotes)
        try sut.saveNotes(updatedNotes)

        #expect(try sut.loadNotes() == updatedNotes)
    }

    @Test func swiftDataRepositoryDeduplicatesSavedNotesByID() throws {
        let container = try SwiftDataCheatSheetNoteRepository.makeInMemoryContainer()
        let legacy = SpyLegacyRepository(notes: [])
        let suite = "CheatSheetTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let widgetSnapshotRepository = WidgetNoteSnapshotRepository(defaults: defaults)
        let sut = SwiftDataCheatSheetNoteRepository(
            container: container,
            legacyRepository: legacy,
            widgetSnapshotRepository: widgetSnapshotRepository
        )
        let id = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000501"))
        let duplicateNotes = [
            CheatSheetNote(
                id: id,
                title: "Original",
                body: "- original",
                updatedAt: Date(timeIntervalSince1970: 1)
            ),
            CheatSheetNote(
                id: id,
                title: "Updated",
                body: "- updated",
                tintHex: CheatSheetPalette.mint.rawValue,
                isPinned: true,
                updatedAt: Date(timeIntervalSince1970: 2)
            )
        ]
        let expectedNotes = [duplicateNotes[1]]

        try sut.saveNotes(duplicateNotes)

        #expect(try sut.loadNotes() == expectedNotes)
        #expect(try widgetSnapshotRepository.loadNote() == expectedNotes[0])
        #expect(legacy.savedNotes.isEmpty)
    }

}

private struct EmptyLegacyRepository: CheatSheetNoteRepository {
    func loadNotes() throws -> [CheatSheetNote] {
        []
    }

    func saveNotes(_ notes: [CheatSheetNote]) throws {}
}

private final class SpyLegacyRepository: CheatSheetNoteRepository, @unchecked Sendable {
    let notes: [CheatSheetNote]
    private let lock = NSLock()
    private var _savedNotes: [[CheatSheetNote]] = []

    var savedNotes: [[CheatSheetNote]] {
        lock.withLock { _savedNotes }
    }

    init(notes: [CheatSheetNote]) {
        self.notes = notes
    }

    func loadNotes() throws -> [CheatSheetNote] {
        notes
    }

    func saveNotes(_ notes: [CheatSheetNote]) throws {
        lock.withLock { _savedNotes.append(notes) }
    }
}

private final class WriteCountingDefaults: UserDefaults {
    private let lock = NSLock()
    private var writes = 0

    var writeCount: Int {
        lock.withLock { writes }
    }

    override func set(_ value: Any?, forKey defaultName: String) {
        lock.withLock { writes += 1 }
        super.set(value, forKey: defaultName)
    }

    override func set(_ value: Bool, forKey defaultName: String) {
        lock.withLock { writes += 1 }
        super.set(value, forKey: defaultName)
    }

    override func removeObject(forKey defaultName: String) {
        lock.withLock { writes += 1 }
        super.removeObject(forKey: defaultName)
    }
}

enum PersistedNoteField: CaseIterable, Sendable {
    case id
    case title
    case body
    case tintHex
    case fontStyle
    case missingFontStyle
    case isPinned
    case updatedAt
    case archivedAt
}
