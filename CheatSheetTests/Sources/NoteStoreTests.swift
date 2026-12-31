import Foundation
import Observation
import Testing

@MainActor
struct NoteStoreTests {
    @Test func initializesWithPinnedNoteSelected() throws {
        let pinnedID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000101"))
        let unpinnedID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000102"))
        let repository = SpyNoteRepository(
            loadedNotes: [
                CheatSheetNote(id: unpinnedID, title: "Local", body: "- local"),
                CheatSheetNote(id: pinnedID, title: "Pinned", body: "- pinned", isPinned: true)
            ]
        )

        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {})

        #expect(sut.selectedNoteID == pinnedID)
        #expect(sut.selectedNote?.title == "Pinned")
    }

    @Test func addNoteInsertsAndSelectsNewNote() {
        let repository = SpyNoteRepository(loadedNotes: [Self.sampleNote(title: "Existing")])
        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {})

        let noteID = sut.addNote()

        #expect(sut.notes.count == 2)
        #expect(sut.notes.first?.title == "New Cheat Sheet")
        #expect(sut.selectedNoteID == noteID)
        #expect(sut.notes.first?.id == noteID)
    }

    @Test func addNoteSupportsCustomQuickCaptureContent() {
        let repository = SpyNoteRepository(loadedNotes: [])
        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {})

        let noteID = sut.addNote(
            title: "Docker Cleanup",
            body: "# Docker Cleanup\n- docker system prune",
            tintHex: CheatSheetPalette.cyan.rawValue
        )

        #expect(sut.notes.first?.id == noteID)
        #expect(sut.notes.first?.title == "Docker Cleanup")
        #expect(sut.notes.first?.body == "# Docker Cleanup\n- docker system prune")
        #expect(sut.notes.first?.tintHex == CheatSheetPalette.cyan.rawValue)
        #expect(sut.selectedNoteID == noteID)
    }

    @Test func noteWithIDReturnsMatchingNote() throws {
        let noteID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000103"))
        let repository = SpyNoteRepository(
            loadedNotes: [
                Self.sampleNote(id: noteID, title: "Find Me"),
                Self.sampleNote(title: "Other")
            ]
        )
        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {})

        #expect(sut.note(with: noteID)?.title == "Find Me")
    }

    @Test func archiveSelectedNoteMovesItToTrashAndSelectsNextActiveNote() throws {
        let firstID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000601"))
        let secondID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000602"))
        let archiveDate = Date(timeIntervalSince1970: 100)
        let repository = SpyNoteRepository(
            loadedNotes: [
                Self.sampleNote(id: firstID, title: "First", isPinned: true),
                Self.sampleNote(id: secondID, title: "Second")
            ]
        )
        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {}, now: { archiveDate })

        sut.archiveSelectedNote()

        let archivedNote = try #require(sut.notes.first { $0.id == firstID })
        #expect(archivedNote.archivedAt == archiveDate)
        #expect(archivedNote.isPinned == false)
        #expect(sut.activeNotes.map(\.id) == [secondID])
        #expect(sut.archivedNotes.map(\.id) == [firstID])
        #expect(sut.selectedNoteID == secondID)
    }

    @Test func archiveAllowsAllActiveNotesToMoveToTrash() {
        let first = Self.sampleNote(title: "First")
        let repository = SpyNoteRepository(loadedNotes: [first])
        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {})

        sut.archiveSelectedNote()

        #expect(sut.activeNotes.isEmpty)
        #expect(sut.archivedNotes.count == 1)
        #expect(sut.selectedNoteID == first.id)
    }

    @Test func setPinnedClearsOtherPinnedNotes() throws {
        let firstID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000201"))
        let secondID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000202"))
        let repository = SpyNoteRepository(
            loadedNotes: [
                CheatSheetNote(id: firstID, title: "First", body: "- first", isPinned: true),
                CheatSheetNote(id: secondID, title: "Second", body: "- second")
            ]
        )
        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {})

        sut.setPinned(secondID)

        #expect(sut.notes.first { $0.id == firstID }?.isPinned == false)
        #expect(sut.notes.first { $0.id == secondID }?.isPinned == true)
        #expect(sut.selectedNoteID == secondID)
    }

    @Test func bindingWritesByNoteIDAfterArrayChanges() throws {
        let firstID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000301"))
        let secondID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000302"))
        let repository = SpyNoteRepository(
            loadedNotes: [
                CheatSheetNote(id: firstID, title: "First", body: "- first"),
                CheatSheetNote(id: secondID, title: "Second", body: "- second")
            ]
        )
        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {})
        let binding = try #require(sut.binding(for: secondID))

        sut.addNote()
        var updated = binding.wrappedValue
        updated.title = "Updated Second"
        binding.wrappedValue = updated

        #expect(sut.notes.first { $0.id == secondID }?.title == "Updated Second")
        #expect(sut.notes.first { $0.id == firstID }?.title == "First")
    }

    @Test func editingNoteDoesNotMoveItToTopOfSidebar() throws {
        let firstID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000501"))
        let secondID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000502"))
        let repository = SpyNoteRepository(
            loadedNotes: [
                CheatSheetNote(id: firstID, title: "First", body: "- first", updatedAt: Date(timeIntervalSince1970: 1)),
                CheatSheetNote(id: secondID, title: "Second", body: "- second", updatedAt: Date(timeIntervalSince1970: 2))
            ]
        )
        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {})
        let binding = try #require(sut.binding(for: secondID))
        var updated = binding.wrappedValue
        updated.body = "- edited second"

        binding.wrappedValue = updated

        #expect(sut.activeNotes.map(\.id) == [firstID, secondID])
        #expect(sut.notes.first { $0.id == secondID }?.body == "- edited second")
    }

    @Test func restoreArchivedNoteReturnsItToActiveNotes() throws {
        let noteID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000701"))
        let restoreDate = Date(timeIntervalSince1970: 200)
        let repository = SpyNoteRepository(
            loadedNotes: [
                Self.sampleNote(id: noteID, title: "Archived", archivedAt: Date(timeIntervalSince1970: 100))
            ]
        )
        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {}, now: { restoreDate })

        sut.restoreArchivedNote(noteID)

        #expect(sut.notes.first { $0.id == noteID }?.archivedAt == nil)
        #expect(sut.notes.first { $0.id == noteID }?.updatedAt == restoreDate)
        #expect(sut.activeNotes.map(\.id) == [noteID])
        #expect(sut.selectedNoteID == noteID)
    }

    @Test func bindingIsUnavailableForArchivedNotes() throws {
        let noteID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000901"))
        let currentDate = Date(timeIntervalSince1970: 200)
        let repository = SpyNoteRepository(
            loadedNotes: [
                Self.sampleNote(id: noteID, title: "Archived", archivedAt: Date(timeIntervalSince1970: 100))
            ]
        )
        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {}, now: { currentDate })

        #expect(sut.binding(for: noteID) == nil)
    }

    @Test func initialSelectionFallsBackToArchivedNoteWhenNoActiveNotesRemain() throws {
        let noteID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000902"))
        let currentDate = Date(timeIntervalSince1970: 200)
        let repository = SpyNoteRepository(
            loadedNotes: [
                Self.sampleNote(id: noteID, title: "Archived", archivedAt: Date(timeIntervalSince1970: 100))
            ]
        )
        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {}, now: { currentDate })

        #expect(sut.selectedNoteID == noteID)
    }

    @Test func leaveTrashSelectsFirstActiveNote() throws {
        let activeID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000903"))
        let archivedID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000904"))
        let repository = SpyNoteRepository(
            loadedNotes: [
                Self.sampleNote(id: activeID, title: "Active"),
                Self.sampleNote(id: archivedID, title: "Archived", archivedAt: Date(timeIntervalSince1970: 100))
            ]
        )
        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {})
        sut.selectedNoteID = archivedID

        sut.leaveTrash()

        #expect(sut.selectedNoteID == activeID)
    }

    @Test func leaveTrashPreservesSelectedRestoredNoteWhenOtherActiveNotesExist() throws {
        let existingActiveID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000908"))
        let restoredID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000909"))
        let currentDate = Date(timeIntervalSince1970: 200)
        let repository = SpyNoteRepository(
            loadedNotes: [
                Self.sampleNote(id: existingActiveID, title: "Pinned", isPinned: true),
                Self.sampleNote(id: restoredID, title: "Restored", archivedAt: Date(timeIntervalSince1970: 100))
            ]
        )
        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {}, now: { currentDate })

        sut.restoreArchivedNote(restoredID)
        sut.leaveTrash()

        #expect(sut.selectedNoteID == restoredID)
    }

    @Test func retryAfterRepeatedLoadFailureKeepsPersistenceSuspended() {
        let repository = SpyNoteRepository(
            loadedNotes: [Self.sampleNote(title: "Real")],
            loadError: CheatSheetStorageError.noteDecodingFailed
        )
        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {})
        let initialStatus = sut.persistenceStatus

        sut.retry()

        #expect(sut.isPersistenceSuspended)
        #expect(sut.persistenceStatus == initialStatus)
        #expect(sut.persistenceStatus.isFailure)
    }

    @Test func enterTrashSelectsMostRecentlyArchivedNote() throws {
        let activeID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000905"))
        let olderArchivedID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000906"))
        let recentArchivedID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000907"))
        let currentDate = Date(timeIntervalSince1970: 250)
        let repository = SpyNoteRepository(
            loadedNotes: [
                Self.sampleNote(id: activeID, title: "Active"),
                Self.sampleNote(id: olderArchivedID, title: "Older", archivedAt: Date(timeIntervalSince1970: 100)),
                Self.sampleNote(id: recentArchivedID, title: "Recent", archivedAt: Date(timeIntervalSince1970: 200))
            ]
        )
        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {}, now: { currentDate })
        sut.selectedNoteID = activeID

        sut.enterTrash()

        #expect(sut.selectedNoteID == recentArchivedID)
    }

    @Test func leaveTrashCreatesNoteWhenNoActiveNotesExist() {
        let repository = SpyNoteRepository(
            loadedNotes: [
                Self.sampleNote(title: "Archived", archivedAt: Date(timeIntervalSince1970: 100))
            ]
        )
        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {})

        sut.leaveTrash()

        #expect(sut.activeNotes.count == 1)
        #expect(sut.selectedNoteID == sut.activeNotes.first?.id)
        #expect(sut.selectedNote?.title == "New Cheat Sheet")
    }

    @Test func leaveTrashCanSkipCreatingNoteWhenCallerWillCreateOne() {
        let currentDate = Date(timeIntervalSince1970: 200)
        let repository = SpyNoteRepository(
            loadedNotes: [
                Self.sampleNote(title: "Archived", archivedAt: Date(timeIntervalSince1970: 100))
            ]
        )
        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {}, now: { currentDate })

        sut.leaveTrash(createNoteIfNeeded: false)

        #expect(sut.activeNotes.isEmpty)
        #expect(sut.archivedNotes.count == 1)
    }

    @Test func expiredArchivedNotesAreRemovedOnStartup() async throws {
        let activeID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000801"))
        let expiredID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000802"))
        let freshID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000803"))
        let currentDate = Date(timeIntervalSince1970: 60 * 24 * 60 * 60)
        let repository = SpyNoteRepository(
            loadedNotes: [
                Self.sampleNote(id: activeID, title: "Active"),
                Self.sampleNote(id: expiredID, title: "Expired", archivedAt: currentDate.addingTimeInterval(-31 * 24 * 60 * 60)),
                Self.sampleNote(id: freshID, title: "Fresh", archivedAt: currentDate.addingTimeInterval(-2 * 24 * 60 * 60))
            ]
        )

        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {}, now: { currentDate })
        await sut.flushPendingChanges()

        #expect(sut.notes.map(\.id) == [activeID, freshID])
        #expect(repository.savedNotes.last?.map(\.id) == [activeID, freshID])
    }

    @Test func flushPendingChangesSavesAndReloadsWidget() async {
        let repository = SpyNoteRepository(loadedNotes: [Self.sampleNote(title: "Existing")])
        var reloadCount = 0
        let sut = NoteStore(repository: repository) {
            reloadCount += 1
        }
        reloadCount = 0

        sut.addNote()
        await sut.flushPendingChanges()

        #expect(repository.savedNotes.last == sut.notes)
        #expect(reloadCount == 1)
        #expect(sut.persistenceStatus.isFailure == false)
    }

    @Test func flushPendingChangesSkipsWidgetReloadForNonWidgetNoteChanges() async throws {
        let pinnedID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000401"))
        let unpinnedID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000402"))
        let repository = SpyNoteRepository(
            loadedNotes: [
                Self.sampleNote(id: pinnedID, title: "Pinned", isPinned: true),
                Self.sampleNote(id: unpinnedID, title: "Draft")
            ]
        )
        var reloadCount = 0
        let sut = NoteStore(repository: repository) {
            reloadCount += 1
        }
        reloadCount = 0
        let draftBinding = try #require(sut.binding(for: unpinnedID))
        var draft = draftBinding.wrappedValue
        draft.body = "- edited draft"

        draftBinding.wrappedValue = draft
        await sut.flushPendingChanges()

        #expect(repository.savedNotes.last == sut.notes)
        #expect(reloadCount == 0)
    }

    @Test func rapidEditsPersistOnlyTheLatestSnapshot() async throws {
        let noteID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000403"))
        let repository = SpyNoteRepository(
            loadedNotes: [Self.sampleNote(id: noteID, title: "Original")]
        )
        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {})
        let binding = try #require(sut.binding(for: noteID))

        var firstEdit = binding.wrappedValue
        firstEdit.title = "First Edit"
        binding.wrappedValue = firstEdit

        var latestEdit = binding.wrappedValue
        latestEdit.title = "Latest Edit"
        binding.wrappedValue = latestEdit
        await sut.flushPendingChanges()

        #expect(repository.savedNotes.last?.first?.title == "Latest Edit")
        #expect(repository.savedNotes.contains { $0.first?.title == "First Edit" } == false)
    }

    @Test func saveFailureUpdatesPersistenceStatusWithoutReloadingWidget() async {
        let repository = SpyNoteRepository(
            loadedNotes: [Self.sampleNote(title: "Existing")],
            saveError: CheatSheetStorageError.repositoryUnavailable
        )
        var reloadCount = 0
        let sut = NoteStore(repository: repository) {
            reloadCount += 1
        }
        reloadCount = 0

        sut.addNote()
        await sut.flushPendingChanges()

        #expect(sut.persistenceStatus.isFailure)
        #expect(reloadCount == 0)
    }

    @Test func flushWithoutChangesDoesNotRewriteStore() async {
        let repository = SpyNoteRepository(loadedNotes: [Self.sampleNote(title: "Existing")])
        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {})

        await sut.flushPendingChanges()

        #expect(repository.savedNotes.isEmpty)
    }

    @Test func flushAfterCompletedSaveDoesNotSaveAgain() async {
        let repository = SpyNoteRepository(loadedNotes: [Self.sampleNote(title: "Existing")])
        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {})

        sut.addNote()
        await sut.flushPendingChanges()
        await sut.flushPendingChanges()

        #expect(repository.savedNotes.count == 1)
        #expect(repository.savedNotes.last == sut.notes)
    }

    @Test func flushPurgesNotesThatExpiredSinceLastSave() async throws {
        let activeID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000a11"))
        let trashedID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000a12"))
        let launchDate = Date(timeIntervalSince1970: 60 * 24 * 60 * 60)
        let clock = TestClock(now: launchDate)
        let repository = SpyNoteRepository(
            loadedNotes: [
                Self.sampleNote(id: activeID, title: "Active"),
                Self.sampleNote(id: trashedID, title: "Trashed", archivedAt: launchDate.addingTimeInterval(-29 * 24 * 60 * 60))
            ]
        )
        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {}, now: { clock.now })
        await sut.flushPendingChanges()
        #expect(repository.savedNotes.isEmpty)

        clock.now = launchDate.addingTimeInterval(2 * 24 * 60 * 60)
        await sut.flushPendingChanges()

        #expect(sut.notes.map(\.id) == [activeID])
        #expect(repository.savedNotes.last?.map(\.id) == [activeID])
    }

    @Test func flushPurgesOldestTrashNoteWhenNewerTrashNotesRemain() async throws {
        let activeID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000a41"))
        let oldestID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000a42"))
        let newerID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000a43"))
        let launchDate = Date(timeIntervalSince1970: 60 * 24 * 60 * 60)
        let clock = TestClock(now: launchDate)
        let repository = SpyNoteRepository(
            loadedNotes: [
                Self.sampleNote(id: oldestID, title: "Oldest", archivedAt: launchDate.addingTimeInterval(-29 * 24 * 60 * 60)),
                Self.sampleNote(id: activeID, title: "Active"),
                Self.sampleNote(id: newerID, title: "Newer", archivedAt: launchDate.addingTimeInterval(-1 * 24 * 60 * 60))
            ]
        )
        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {}, now: { clock.now })

        clock.now = launchDate.addingTimeInterval(2 * 24 * 60 * 60)
        await sut.flushPendingChanges()

        #expect(sut.notes.map(\.id) == [activeID, newerID])
        #expect(repository.savedNotes.last?.map(\.id) == [activeID, newerID])
    }

    @Test func flushRetriesFailedSave() async {
        let repository = SpyNoteRepository(
            loadedNotes: [Self.sampleNote(title: "Existing")],
            saveError: CheatSheetStorageError.repositoryUnavailable
        )
        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {})

        sut.addNote()
        await sut.flushPendingChanges()
        #expect(sut.persistenceStatus.isFailure)

        repository.saveError = nil
        await sut.flushPendingChanges()

        #expect(repository.savedNotes.last == sut.notes)
        #expect(sut.persistenceStatus.isFailure == false)
    }

    @Test func recoveringToEmptyStoreNotifiesSuspensionObservers() {
        let repository = SpyNoteRepository(
            loadedNotes: [],
            loadError: CheatSheetStorageError.noteDecodingFailed
        )
        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {})
        let didChange = ObservationFlag()
        withObservationTracking {
            _ = sut.isPersistenceSuspended
        } onChange: {
            didChange.set()
        }

        repository.loadError = nil
        sut.retryLoad()

        #expect(sut.isPersistenceSuspended == false)
        #expect(didChange.value)
    }

    @Test func activeNoteIDsFollowMembershipButNotContentEdits() throws {
        let firstID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000a01"))
        let secondID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000a02"))
        let repository = SpyNoteRepository(
            loadedNotes: [
                Self.sampleNote(id: firstID, title: "First"),
                Self.sampleNote(id: secondID, title: "Second")
            ]
        )
        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {})
        #expect(sut.activeNoteIDs == [firstID, secondID])
        #expect(sut.selectedNoteIsActive)

        let binding = try #require(sut.binding(for: firstID))
        var edited = binding.wrappedValue
        edited.body = "- edited"
        let contentEditChangedIDs = ObservationFlag()
        withObservationTracking {
            _ = sut.activeNoteIDs
        } onChange: {
            contentEditChangedIDs.set()
        }
        binding.wrappedValue = edited
        #expect(sut.activeNoteIDs == [firstID, secondID])
        #expect(contentEditChangedIDs.value == false)

        let archiveChangedIDs = ObservationFlag()
        withObservationTracking {
            _ = sut.activeNoteIDs
        } onChange: {
            archiveChangedIDs.set()
        }
        sut.archiveNote(secondID)
        #expect(sut.activeNoteIDs == [firstID])
        #expect(archiveChangedIDs.value)

        sut.archiveNote(firstID)
        #expect(sut.activeNoteIDs.isEmpty)
        #expect(sut.selectedNoteIsActive == false)
    }

    @Test func typingDoesNotChangeTheListOfNoteIDs() throws {
        let notes = (0..<50).map { Self.sampleNote(title: "Note \($0)") }
        let sut = NoteStore(repository: SpyNoteRepository(loadedNotes: notes), reloadWidgetTimelines: {})
        #expect(sut.filteredNoteIDs == notes.map(\.id))

        let binding = try #require(sut.binding(for: notes[30].id))
        let editChangedIDs = ObservationFlag()
        withObservationTracking {
            _ = sut.filteredNoteIDs
        } onChange: {
            editChangedIDs.set()
        }
        binding.wrappedValue.body = "- typed"
        binding.wrappedValue.title = "Typed"
        #expect(editChangedIDs.value == false)
        #expect(sut.filteredNoteIDs == notes.map(\.id))
        #expect(sut.note(with: notes[30].id)?.body == "- typed")
        #expect(sut.activeNotes[30].title == "Typed")

        let pinChangedIDs = ObservationFlag()
        withObservationTracking {
            _ = sut.filteredNoteIDs
        } onChange: {
            pinChangedIDs.set()
        }
        binding.wrappedValue.isPinned = true
        #expect(pinChangedIDs.value)
        #expect(sut.filteredNoteIDs.first == notes[30].id)
    }

    @Test func rowObserversSeeEditsToTheirNote() throws {
        let note = Self.sampleNote(title: "Row")
        let sut = NoteStore(repository: SpyNoteRepository(loadedNotes: [note]), reloadWidgetTimelines: {})
        let binding = try #require(sut.binding(for: note.id))
        let didChange = ObservationFlag()
        withObservationTracking {
            _ = sut.note(with: note.id)
        } onChange: {
            didChange.set()
        }

        binding.wrappedValue.body = "- edited"

        #expect(didChange.value)
    }

    @Test(arguments: ["", "  ", "docker", "no match"])
    func filteredNoteIDsMatchFilteredNotes(searchText: String) throws {
        let notes = ["Docker", "Git", "Vim"].map { Self.sampleNote(title: $0, isPinned: $0 == "Vim") }
        let sut = NoteStore(repository: SpyNoteRepository(loadedNotes: notes), reloadWidgetTimelines: {})
        sut.searchText = searchText
        #expect(sut.filteredNoteIDs == sut.filteredNotes.map(\.id))

        try #require(sut.binding(for: notes[1].id)).wrappedValue.body = "docker run"

        #expect(sut.filteredNoteIDs == sut.filteredNotes.map(\.id))
        #expect(sut.filteredNoteIDs.contains(notes[1].id) == (searchText != "no match"))
    }

    @Test func cachedSearchAndRowPreviewFollowBridgedEdits() throws {
        let note = CheatSheetNote(title: "Draft", body: "- needle")
        let sut = NoteStore(repository: SpyNoteRepository(loadedNotes: [note]), reloadWidgetTimelines: {})
        let binding = try #require(sut.binding(for: note.id))
        sut.searchText = "needle"
        #expect(sut.filteredNoteIDs == [note.id])

        binding.wrappedValue.body = try Self.bridgedText("# Draft\r\n- café")
        #expect(sut.filteredNoteIDs.isEmpty)
        #expect(sut.note(with: note.id)?.previewLine == "café")

        binding.wrappedValue.body = try Self.bridgedText("# Draft\r\n- café needle")
        #expect(sut.filteredNoteIDs == [note.id])
        let match = try #require(sut.filteredNotes.first)
        #expect(match.body.isContiguousUTF8)
        #expect(match.previewLine == "café needle")
    }

    @Test func lookupsFollowNotesThroughEveryReorder() throws {
        let notes = (0..<6).map { Self.sampleNote(title: "Note \($0)") }
        let repository = SpyNoteRepository(loadedNotes: notes)
        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {})
        func expectOwnNotes(_ missingIDs: [CheatSheetNote.ID] = [], sourceLocation: SourceLocation = #_sourceLocation) {
            for note in sut.notes {
                #expect(sut.note(with: note.id) == note, sourceLocation: sourceLocation)
                #expect(sut.binding(for: note.id)?.wrappedValue == (note.isArchived ? nil : note), sourceLocation: sourceLocation)
            }
            for id in missingIDs {
                #expect(sut.note(with: id) == nil, sourceLocation: sourceLocation)
                #expect(sut.binding(for: id) == nil, sourceLocation: sourceLocation)
            }
            #expect(sut.filteredNoteIDs == sut.activeNotes.map(\.id), sourceLocation: sourceLocation)
        }
        let staleBinding = try #require(sut.binding(for: notes[2].id))

        expectOwnNotes([UUID()])
        sut.addNote()
        expectOwnNotes()
        try #require(sut.binding(for: notes[4].id)).wrappedValue.isPinned = true
        expectOwnNotes()
        sut.archiveNote(notes[2].id)
        expectOwnNotes()
        sut.permanentlyDeleteArchivedNote(notes[2].id)
        expectOwnNotes([notes[2].id])

        staleBinding.wrappedValue.body = "- late write"
        #expect(staleBinding.wrappedValue.id == notes[2].id)
        expectOwnNotes([notes[2].id])

        repository.loadedNotes = [notes[5], notes[0]]
        sut.retryLoad()
        #expect(sut.notes.map(\.id) == [notes[5].id, notes[0].id])
        expectOwnNotes([notes[1].id, notes[4].id])
    }

    @Test func workerDropsSnapshotOlderThanOneAlreadyStarted() async throws {
        let repository = SpyNoteRepository(loadedNotes: [])
        let worker = NotePersistenceWorker(repository: repository)
        let older = [Self.sampleNote(title: "Older")]
        let newer = [Self.sampleNote(title: "Newer")]

        try await worker.save(newer, generation: 2)
        try await worker.save(older, generation: 1)

        #expect(repository.savedNotes == [newer])
    }

    @Test func unchangedBindingWriteIsNotAnEdit() async throws {
        let noteID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000a21"))
        let repository = SpyNoteRepository(loadedNotes: [Self.sampleNote(id: noteID, title: "Same")])
        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {}, now: { Date(timeIntervalSince1970: 99) })
        let binding = try #require(sut.binding(for: noteID))

        binding.wrappedValue = binding.wrappedValue
        await sut.flushPendingChanges()

        #expect(sut.notes.first?.updatedAt == Date(timeIntervalSince1970: 1))
        #expect(repository.savedNotes.isEmpty)
    }

    @Test func reencodedTextIsSavedEvenThoughItComparesEqual() async throws {
        let noteID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000a51"))
        let precomposed = CheatSheetNote(
            id: noteID,
            title: "Caf\u{E9}",
            body: "- caf\u{E9}",
            updatedAt: Date(timeIntervalSince1970: 1)
        )
        let repository = SpyNoteRepository(loadedNotes: [precomposed])
        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {})
        let binding = try #require(sut.binding(for: noteID))
        var decomposedTitle = binding.wrappedValue
        decomposedTitle.title = "Cafe\u{301}"
        #expect(decomposedTitle.title == precomposed.title)
        binding.wrappedValue = decomposedTitle
        await sut.flushPendingChanges()
        let savedTitle = try #require(repository.savedNotes.last?.first?.title)
        #expect(Array(savedTitle.utf8) == Array("Cafe\u{301}".utf8))

        var decomposedBody = binding.wrappedValue
        decomposedBody.body = "- cafe\u{301}"
        #expect(decomposedBody.body == precomposed.body)
        binding.wrappedValue = decomposedBody
        await sut.flushPendingChanges()
        let savedBody = try #require(repository.savedNotes.last?.first?.body)
        #expect(Array(savedBody.utf8) == Array("- cafe\u{301}".utf8))
    }

    @Test(arguments: [
        "caf\u{E9} \u{F1}and\u{FA} \u{FC}ber",
        "cafe\u{301} n\u{303}andu\u{301}",
        "caf\u{E9} one\r\ntwo\rthree\n",
        "\u{1F468}\u{200D}\u{1F469}\u{200D}\u{1F467} \u{1F1EA}\u{1F1F8} \u{1F469}\u{1F3FD}\u{200D}\u{1F4BB}",
        "caf\u{E9}\0after nul",
        "\u{65E5}\u{672C}\u{8A9E} \u{1112}\u{1161}\u{11AB} \u{FEFF}\u{200B}\u{2028}"
    ])
    func typedTextIsStoredAsNativeTextWithTheSameScalars(text: String) async throws {
        let noteID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000a61"))
        let repository = SpyNoteRepository(loadedNotes: [Self.sampleNote(id: noteID, title: "Draft")])
        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {})
        let binding = try #require(sut.binding(for: noteID))

        binding.wrappedValue.title = try Self.bridgedText(text)
        binding.wrappedValue.body = try Self.bridgedText("- \(text)")
        await sut.flushPendingChanges()

        let savedNote = try #require(repository.savedNotes.last?.first)
        for note in [try #require(sut.note(with: noteID)), try #require(sut.activeNotes.first), savedNote] {
            #expect(note.title.isContiguousUTF8)
            #expect(note.body.isContiguousUTF8)
            #expect(Array(note.title.unicodeScalars) == Array(text.unicodeScalars))
            #expect(Array(note.body.unicodeScalars) == Array("- \(text)".unicodeScalars))
        }
    }

    @Test func quickCaptureTextIsStoredAsNativeText() throws {
        let sut = NoteStore(repository: SpyNoteRepository(loadedNotes: []), reloadWidgetTimelines: {})
        let text = "caf\u{E9}\r\ncafe\u{301}"

        sut.addNote(title: try Self.bridgedText(text), body: try Self.bridgedText(text))

        let note = try #require(sut.notes.first)
        #expect(note.title.isContiguousUTF8)
        #expect(note.body.isContiguousUTF8)
        #expect(Array(note.title.unicodeScalars) == Array(text.unicodeScalars))
        #expect(Array(note.body.unicodeScalars) == Array(text.unicodeScalars))
    }

    @Test(arguments: [0xD83D, 0xDE00] as [unichar])
    func unpairedSurrogateDoesNotStopTheSave(surrogate: unichar) async throws {
        let noteID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000a62"))
        let repository = SwiftDataCheatSheetNoteRepository(
            container: try SwiftDataCheatSheetNoteRepository.makeInMemoryContainer()
        )
        try repository.saveNotes([Self.sampleNote(id: noteID, title: "Draft")])
        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {})
        let binding = try #require(sut.binding(for: noteID))
        let units = Array("caf\u{E9} ".utf16) + [surrogate] + Array(" end".utf16)

        binding.wrappedValue.body = NSString(characters: units, length: units.count) as String
        await sut.flushPendingChanges()

        #expect(sut.persistenceStatus.isFailure == false)
        #expect(try repository.loadNotes().map(\.body) == ["caf\u{E9} \u{FFFD} end"])
    }

    /// Text in the form that a text field or text editor sends.
    private static func bridgedText(_ text: String) throws -> String {
        let bridged = NSString(string: text) as String
        try #require(!bridged.isContiguousUTF8)
        return bridged
    }

    @Test func pinningTheOnlyPinnedNoteAgainDoesNotSave() async throws {
        let pinnedID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000a31"))
        let otherID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000a32"))
        let repository = SpyNoteRepository(
            loadedNotes: [
                Self.sampleNote(id: pinnedID, title: "Pinned", isPinned: true),
                Self.sampleNote(id: otherID, title: "Other")
            ]
        )
        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {})
        sut.selectedNoteID = otherID

        sut.setPinned(pinnedID)
        await sut.flushPendingChanges()

        #expect(sut.selectedNoteID == pinnedID)
        #expect(repository.savedNotes.isEmpty)
    }

    @Test func filtersLargeNoteCollectionDeterministically() {
        let notes = (0..<500).map { index in
            CheatSheetNote(
                title: index == 377 ? "Needle Command" : "Command \(index)",
                body: "- command \(index)",
                isPinned: index == 499,
                updatedAt: Date(timeIntervalSince1970: TimeInterval(index))
            )
        }
        let repository = SpyNoteRepository(loadedNotes: notes)
        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {})

        sut.searchText = "needle"

        #expect(sut.filteredNotes.map(\.title) == ["Needle Command"])
        #expect(sut.activeNotes.first?.title == "Command 499")
        #expect(sut.activeNotes.count == 500)
    }

    @Test func everydaySearchDoesNotAskFoundation() {
        let title = SearchCountingString(counting: "Docker notes")
        let repository = SpyNoteRepository(loadedNotes: [Self.note(countingSearchesIn: title)])
        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {})

        sut.searchText = "missing"
        #expect(sut.filteredNotes.isEmpty)
        sut.searchText = "NOTES"
        #expect(sut.filteredNotes.count == 1)
        #expect(title.searchCount == 0)

        #expect((title as String).localizedCaseInsensitiveContains("NOTES"))
        #expect(title.searchCount == 1)
    }

    @Test func repeatedSearchReadsDoNotScanAgain() {
        let active = SearchCountingString(counting: "Caf\u{E9}")
        let archived = SearchCountingString(counting: "Trashed caf\u{E9}")
        let repository = SpyNoteRepository(loadedNotes: [
            Self.note(countingSearchesIn: active),
            Self.note(countingSearchesIn: archived, archivedAt: .now)
        ])
        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {})
        // Foundation answers a query with an accent, so each scan is counted.
        sut.searchText = "caf\u{E9}"

        for _ in 0..<3 {
            #expect(sut.filteredNotes.count == 1)
            #expect(sut.filteredArchivedNotes.count == 1)
        }

        #expect(active.searchCount == 1)
        #expect(archived.searchCount == 1)
    }

    @Test func searchResultsFollowEveryNoteAndQueryChange() throws {
        let firstID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000b01"))
        let secondID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000b02"))
        let repository = SpyNoteRepository(loadedNotes: [
            CheatSheetNote(id: firstID, title: "First", body: "needle"),
            CheatSheetNote(id: secondID, title: "Second", body: "hay")
        ])
        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {})
        sut.searchText = "needle"
        #expect(sut.filteredNotes.map(\.id) == [firstID])

        let second = try #require(sut.binding(for: secondID))
        second.wrappedValue.body = "hay needle"
        #expect(sut.filteredNotes.map(\.id) == [firstID, secondID])
        #expect(sut.filteredNotes.last?.body == "hay needle")

        sut.setPinned(secondID)
        #expect(sut.filteredNotes.map(\.id) == [secondID, firstID])

        #expect(sut.filteredArchivedNotes.isEmpty)
        sut.archiveNote(firstID)
        #expect(sut.filteredNotes.map(\.id) == [secondID])
        #expect(sut.filteredArchivedNotes.map(\.id) == [firstID])

        sut.permanentlyDeleteArchivedNote(firstID)
        #expect(sut.filteredArchivedNotes.isEmpty)

        sut.searchText = " NEEDLE\n"
        #expect(sut.filteredNotes.map(\.id) == [secondID])
        sut.searchText = "nothing"
        #expect(sut.filteredNotes.isEmpty)
        sut.searchText = " \n"
        #expect(sut.filteredNotes.map(\.id) == [secondID])
    }

    @Test func searchRunsAgainAfterTheLocaleChanges() {
        let region = TestLocale(identifier: "en_US")
        let repository = SpyNoteRepository(loadedNotes: [Self.sampleNote(title: "GIT")])
        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {}, locale: { region.locale })
        sut.searchText = "git"
        #expect(sut.filteredNotes.count == 1)

        region.locale = Locale(identifier: "tr_TR")
        #expect(sut.filteredNotes.isEmpty)
    }

    @Test func cachedSearchStillNotifiesObservers() throws {
        let noteID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000b03"))
        let repository = SpyNoteRepository(loadedNotes: [CheatSheetNote(id: noteID, title: "Needle", body: "")])
        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {})
        sut.searchText = "needle"
        _ = sut.filteredNotes

        func isNotified(by change: () throws -> Void) rethrows -> Bool {
            let didChange = ObservationFlag()
            withObservationTracking {
                _ = sut.filteredNotes
            } onChange: {
                didChange.set()
            }
            try change()
            return didChange.value
        }

        #expect(try isNotified { try #require(sut.binding(for: noteID)).wrappedValue.body = "x" })
        #expect(isNotified { sut.searchText = "need" })
    }

    @Test func failedLoadStartsEmptyAndSuspendsPersistence() {
        let repository = SpyNoteRepository(
            loadedNotes: [Self.sampleNote(title: "Real")],
            loadError: CheatSheetStorageError.noteDecodingFailed
        )

        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {})

        // Starter notes would be indistinguishable from real data to the user.
        #expect(sut.notes.isEmpty)
        #expect(sut.persistenceStatus.isFailure)
        #expect(sut.isPersistenceSuspended)
    }

    @Test func failedLoadDoesNotOverwriteStoredNotesOnEdit() async {
        let repository = SpyNoteRepository(
            loadedNotes: [Self.sampleNote(title: "Real")],
            loadError: CheatSheetStorageError.noteDecodingFailed
        )
        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {})

        sut.addNote()
        await sut.flushPendingChanges()

        // A save here would delete every stored note the load could not read.
        #expect(repository.savedNotes.isEmpty)
    }

    @Test func retryLoadRecoversNotesAndResumesPersistence() async throws {
        let noteID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000901"))
        let repository = SpyNoteRepository(
            loadedNotes: [Self.sampleNote(id: noteID, title: "Recovered")],
            loadError: CheatSheetStorageError.noteDecodingFailed
        )
        let sut = NoteStore(repository: repository, reloadWidgetTimelines: {})
        #expect(sut.isPersistenceSuspended)

        repository.loadError = nil
        sut.retryLoad()

        #expect(sut.notes.map(\.id) == [noteID])
        #expect(sut.isPersistenceSuspended == false)
        #expect(sut.persistenceStatus.isFailure == false)

        sut.addNote()
        await sut.flushPendingChanges()
        #expect(repository.savedNotes.isEmpty == false)
    }

    private static func sampleNote(
        id: UUID = UUID(),
        title: String,
        isPinned: Bool = false,
        archivedAt: Date? = nil
    ) -> CheatSheetNote {
        CheatSheetNote(
            id: id,
            title: title,
            body: "- \(title)",
            isPinned: isPinned,
            updatedAt: Date(timeIntervalSince1970: 1),
            archivedAt: archivedAt
        )
    }

    /// Sets the title after `init`, which may copy its text and lose the counter.
    private static func note(countingSearchesIn title: SearchCountingString, archivedAt: Date? = nil) -> CheatSheetNote {
        var note = CheatSheetNote(title: "", body: "", archivedAt: archivedAt)
        note.title = title as String
        return note
    }
}

private final class SpyNoteRepository: CheatSheetNoteRepository, @unchecked Sendable {
    private struct State {
        var loadedNotes: [CheatSheetNote]
        var loadError: (any Error)?
        var saveError: (any Error)?
        var savedNotes: [[CheatSheetNote]] = []
    }

    private let lock = NSLock()
    private var state: State

    var loadedNotes: [CheatSheetNote] {
        get { lock.withLock { state.loadedNotes } }
        set { lock.withLock { state.loadedNotes = newValue } }
    }

    var loadError: (any Error)? {
        get { lock.withLock { state.loadError } }
        set { lock.withLock { state.loadError = newValue } }
    }

    var saveError: (any Error)? {
        get { lock.withLock { state.saveError } }
        set { lock.withLock { state.saveError = newValue } }
    }

    var savedNotes: [[CheatSheetNote]] {
        lock.withLock { state.savedNotes }
    }

    init(
        loadedNotes: [CheatSheetNote],
        loadError: (any Error)? = nil,
        saveError: (any Error)? = nil
    ) {
        state = State(loadedNotes: loadedNotes, loadError: loadError, saveError: saveError)
    }

    func loadNotes() throws -> [CheatSheetNote] {
        try lock.withLock {
            if let loadError = state.loadError {
                throw loadError
            }

            return state.loadedNotes
        }
    }

    func saveNotes(_ notes: [CheatSheetNote]) throws {
        try lock.withLock {
            if let saveError = state.saveError {
                throw saveError
            }

            state.savedNotes.append(notes)
        }
    }
}

private final class ObservationFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var isSet = false

    var value: Bool {
        lock.withLock { isSet }
    }

    func set() {
        lock.withLock { isSet = true }
    }
}

/// Counts the Foundation searches that run on a string bridged from it.
private final class SearchCountingString: NSString, @unchecked Sendable {
    private var text: NSString = ""
    private(set) var searchCount = 0

    convenience init(counting text: String) {
        self.init()
        self.text = text as NSString
    }

    override var length: Int { text.length }

    override func character(at index: Int) -> unichar {
        text.character(at: index)
    }

    override func copy(with zone: NSZone? = nil) -> Any {
        self
    }

    override func range(
        of searchString: String,
        options mask: NSString.CompareOptions = [],
        range searchRange: NSRange,
        locale: Locale?
    ) -> NSRange {
        searchCount += 1
        return super.range(of: searchString, options: mask, range: searchRange, locale: locale)
    }
}

private final class TestLocale {
    var locale: Locale

    init(identifier: String) {
        locale = Locale(identifier: identifier)
    }
}

private final class TestClock {
    var now: Date

    init(now: Date) {
        self.now = now
    }
}
