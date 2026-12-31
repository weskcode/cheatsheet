import Foundation
import Observation
import OSLog
import SwiftUI
import WidgetKit

private let noteStoreLogger = Logger(subsystem: "com.wesleykeetch.wesleycheatsheet", category: "Persistence")

enum PersistenceStatus: Equatable {
    case ready
    case saving
    case saved(Date)
    case loadFailed(String)
    case saveFailed(String)

    var isFailure: Bool {
        switch self {
        case .loadFailed, .saveFailed: true
        case .ready, .saving, .saved: false
        }
    }
}

@Observable
@MainActor
final class NoteStore {
    var notes: [CheatSheetNote] {
        didSet {
            guard !isApplyingContentEdit else { return }
            rebuildNoteCaches()
        }
    }
    var searchText = ""
    var shouldRequestReview = false
    private(set) var persistenceStatus: PersistenceStatus = .ready
    private(set) var activeNotes: [CheatSheetNote] = [] {
        didSet { activeSearch = nil }
    }
    private(set) var archivedNotes: [CheatSheetNote] = [] {
        didSet { archivedSearch = nil }
    }
    /// Changes only when a note is added, removed, pinned, trashed, or restored,
    /// so views can check membership without depending on every keystroke.
    private(set) var activeNoteIDs: Set<CheatSheetNote.ID> = []
    /// The ids of `activeNotes` in order. Like `activeNoteIDs`, it does not change on a keystroke.
    private(set) var activeNoteOrder: [CheatSheetNote.ID] = []
    /// Positions in `notes`. Read it through `noteIndex(for:)`, which checks each position.
    @ObservationIgnored
    private var noteIndexes: [CheatSheetNote.ID: Int] = [:]

    var selectedNoteID: CheatSheetNote.ID? {
        didSet {
            guard selectedNoteID == nil else { return }
            guard let fallbackNoteID = activeNotes.first?.id ?? archivedNotes.first?.id else { return }
            selectedNoteID = fallbackNoteID
        }
    }

    @ObservationIgnored
    private let repository: any CheatSheetNoteRepository
    @ObservationIgnored
    private let reloadWidgetTimelines: () -> Void
    @ObservationIgnored
    private let now: () -> Date
    @ObservationIgnored
    private let locale: () -> Locale
    @ObservationIgnored
    private let persistenceWorker: NotePersistenceWorker
    @ObservationIgnored
    private var lastReloadedWidgetNote: CheatSheetNote?
    @ObservationIgnored
    private var saveTask: Task<Void, Never>?
    /// Set when the initial load failed. Saving a snapshot the store never
    /// managed to read would overwrite the durable store with partial data, so
    /// persistence stays suspended until a reload succeeds. Observed, because
    /// views disable editing while it is set.
    private(set) var isPersistenceSuspended = false
    @ObservationIgnored
    private var saveGeneration = 0
    @ObservationIgnored
    private var isApplyingContentEdit = false
    @ObservationIgnored
    private var activeSearch: CompletedSearch?
    @ObservationIgnored
    private var archivedSearch: CompletedSearch?

    /// The last search result. Any change to the notes it came from discards it.
    private struct CompletedSearch {
        let query: String
        let locale: Locale
        let results: [CheatSheetNote]
    }

    init(
        repository: any CheatSheetNoteRepository = CheatSheetNoteRepositoryFactory.live(),
        reloadWidgetTimelines: @escaping () -> Void = { WidgetCenter.shared.reloadAllTimelines() },
        now: @escaping () -> Date = Date.init,
        locale: @escaping () -> Locale = { .current }
    ) {
        self.repository = repository
        self.reloadWidgetTimelines = reloadWidgetTimelines
        self.now = now
        self.locale = locale
        persistenceWorker = NotePersistenceWorker(repository: repository)

        let storedNotes: [CheatSheetNote]
        let loadError: (any Error)?
        do {
            storedNotes = try repository.loadNotes()
            loadError = nil
            persistenceStatus = .ready
        } catch {
            // Start empty rather than with starter notes: starter content is
            // indistinguishable from real data to the user, and persisting it
            // would destroy whatever the store still holds.
            storedNotes = []
            loadError = error
        }

        notes = Self.removingExpiredArchivedNotes(from: storedNotes, now: now())
        rebuildNoteCaches()
        selectedNoteID = activeNotes.first(where: \.isPinned)?.id ?? activeNotes.first?.id ?? archivedNotes.first?.id
        lastReloadedWidgetNote = Self.widgetNote(in: notes)
        if let loadError {
            handleLoadFailure(loadError)
        }
        reloadWidgetTimelines()

        if notes != storedNotes {
            persistImmediately()
        }
    }

    var filteredNotes: [CheatSheetNote] {
        filter(activeNotes, reusing: &activeSearch)
    }

    var filteredArchivedNotes: [CheatSheetNote] {
        filter(archivedNotes, reusing: &archivedSearch)
    }

    private func filter(_ notes: [CheatSheetNote], reusing search: inout CompletedSearch?) -> [CheatSheetNote] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else {
            search = nil
            return notes
        }

        let locale = locale()
        if let search, search.query.utf8.elementsEqual(query.utf8), search.locale == locale {
            return search.results
        }

        let matcher = NoteSearchMatcher(query: query, locale: locale)
        let results = notes.filter { matcher.matches($0.title) || matcher.matches($0.body) }
        search = CompletedSearch(query: query, locale: locale, results: results)
        return results
    }

    var selectedNote: CheatSheetNote? {
        guard let selectedNoteID else { return nil }
        return note(with: selectedNoteID)
    }

    var selectedNoteIsActive: Bool {
        guard let selectedNoteID else { return false }
        return activeNoteIDs.contains(selectedNoteID)
    }

    /// The ids of `filteredNotes`. Without a search it reads only the order,
    /// so a keystroke does not make a list compare every note.
    var filteredNoteIDs: [CheatSheetNote.ID] {
        let hasQuery = !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return hasQuery ? filteredNotes.map(\.id) : activeNoteOrder
    }

    func binding(for id: CheatSheetNote.ID) -> Binding<CheatSheetNote>? {
        guard let initialNote = note(with: id), !initialNote.isArchived else { return nil }

        return Binding {
            self.note(with: id) ?? initialNote
        } set: { updatedNote in
            guard let index = self.noteIndex(for: id) else { return }
            let previousNote = self.notes[index]
            var note = updatedNote
            note.makeTextNative()
            // SwiftUI can write a binding without changing it; that is not an edit.
            guard !note.isIdentical(to: previousNote) else { return }
            note.updatedAt = self.now()
            self.isApplyingContentEdit = true
            self.notes[index] = note
            self.isApplyingContentEdit = false

            if note.isPinned != previousNote.isPinned || note.archivedAt != previousNote.archivedAt {
                self.rebuildNoteCaches()
            } else if let activeIndex = self.activeNoteOrder.firstIndex(of: id) {
                self.activeNotes[activeIndex] = note
            } else if let archivedIndex = self.archivedNotes.firstIndex(where: { $0.id == id }) {
                self.archivedNotes[archivedIndex] = note
            }
            self.schedulePersist()
        }
    }

    nonisolated static var defaultNoteTitle: String {
        String(localized: "note.default.title", defaultValue: "New Cheat Sheet")
    }

    private nonisolated static var defaultNoteBody: String {
        "# \(defaultNoteTitle)\n- "
    }

    @discardableResult
    func addNote(
        title: String = NoteStore.defaultNoteTitle,
        body: String = NoteStore.defaultNoteBody,
        tintHex: String = CheatSheetPalette.blue.rawValue
    ) -> CheatSheetNote.ID {
        let note = CheatSheetNote(
            title: title,
            body: body,
            tintHex: tintHex
        )
        notes.insert(note, at: 0)
        selectedNoteID = note.id
        persistImmediately()
        return note.id
    }

    func note(with id: CheatSheetNote.ID) -> CheatSheetNote? {
        noteIndex(for: id).map { notes[$0] }
    }

    private func noteIndex(for id: CheatSheetNote.ID) -> Int? {
        let notes = notes
        if let index = noteIndexes[id], notes.indices.contains(index), notes[index].id == id {
            return index
        }
        return notes.firstIndex { $0.id == id }
    }

    func archiveSelectedNote() {
        guard let selectedNoteID else { return }
        archiveNote(selectedNoteID)
    }

    func archiveNote(_ noteID: CheatSheetNote.ID) {
        guard let index = notes.firstIndex(where: { $0.id == noteID && !$0.isArchived }) else { return }
        let archiveDate = now()
        var note = notes[index]
        note.archivedAt = archiveDate
        note.isPinned = false
        note.updatedAt = archiveDate
        notes[index] = note
        selectedNoteID = activeNotes.first?.id ?? noteID
        persistImmediately()
    }

    func restoreArchivedNote(_ noteID: CheatSheetNote.ID) {
        guard let index = notes.firstIndex(where: { $0.id == noteID && $0.isArchived }) else { return }
        var note = notes[index]
        note.archivedAt = nil
        note.updatedAt = now()
        notes[index] = note
        selectedNoteID = noteID
        persistImmediately()
    }

    func permanentlyDeleteArchivedNote(_ noteID: CheatSheetNote.ID) {
        guard notes.contains(where: { $0.id == noteID && $0.isArchived }) else { return }
        notes.removeAll { $0.id == noteID && $0.isArchived }
        selectedNoteID = activeNotes.first?.id ?? archivedNotes.first?.id
        persistImmediately()
    }

    func enterTrash() {
        guard let archivedNoteID = archivedNotes.first?.id else { return }
        selectedNoteID = archivedNoteID
    }

    func leaveTrash(createNoteIfNeeded: Bool = true) {
        guard let activeNoteID = activeNotes.first?.id else {
            if createNoteIfNeeded {
                addNote()
            }
            return
        }

        if let selectedNoteID,
           activeNotes.contains(where: { $0.id == selectedNoteID }) {
            return
        }

        selectedNoteID = activeNoteID
    }

    func setPinned(_ noteID: CheatSheetNote.ID) {
        if notes.allSatisfy({ $0.isPinned == ($0.id == noteID && !$0.isArchived) }) {
            selectedNoteID = noteID
            return
        }
        let isNewPin = notes.first(where: { $0.id == noteID })?.isPinned == false
        notes = notes.map { note in
            var copy = note
            copy.isPinned = !note.isArchived && note.id == noteID
            copy.updatedAt = note.id == noteID ? now() : note.updatedAt
            return copy
        }
        selectedNoteID = noteID
        persistImmediately()

        if isNewPin {
            recordPinForReviewPrompt()
        }
    }

    /// Requests a review prompt once the user has pinned `reviewPromptPinThreshold`
    /// distinct notes over the app's lifetime -- a proxy for having engaged with
    /// the widget feature, not just opened the app. Fires at most once per install.
    private static let reviewPromptPinThreshold = 5

    private func recordPinForReviewPrompt() {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: "hasRequestedReviewAfterPinning") else { return }
        let pinCount = defaults.integer(forKey: "pinNoteCount") + 1
        defaults.set(pinCount, forKey: "pinNoteCount")

        guard pinCount >= Self.reviewPromptPinThreshold else { return }
        defaults.set(true, forKey: "hasRequestedReviewAfterPinning")
        shouldRequestReview = true
    }

    func flushPendingChanges() async {
        guard !isPersistenceSuspended else { return }
        let didPurgeExpiredNotes = purgeExpiredArchivedNotes()
        guard didPurgeExpiredNotes || hasUnsavedOrUnconfirmedChanges else { return }
        let snapshot = snapshotForPersistence()
        saveTask?.cancel()
        saveTask = nil
        await persist(snapshot)
    }

    /// Re-reads the durable store after a failed load. On success the in-memory
    /// notes are replaced and persistence resumes.
    func retryLoad() {
        do {
            let storedNotes = try repository.loadNotes()
            notes = Self.removingExpiredArchivedNotes(from: storedNotes, now: now())
            selectedNoteID = activeNotes.first(where: \.isPinned)?.id
                ?? activeNotes.first?.id
                ?? archivedNotes.first?.id
            lastReloadedWidgetNote = Self.widgetNote(in: notes)
            isPersistenceSuspended = false
            persistenceStatus = .ready

            if notes != storedNotes {
                persistImmediately()
            }
        } catch {
            handleLoadFailure(error)
        }
    }

    /// Retries whichever kind of failure is currently showing: re-reads the
    /// store after a load failure, or re-attempts writing the in-memory notes
    /// after a save failure.
    func retry() {
        if isPersistenceSuspended {
            retryLoad()
        } else {
            persistImmediately()
        }
    }

    /// False only when the last save succeeded and nothing changed since, so a
    /// flush can skip rewriting the store. A save in flight or a failed save
    /// still flushes, which keeps quit and background saves durable.
    private var hasUnsavedOrUnconfirmedChanges: Bool {
        switch persistenceStatus {
        case .ready, .saved:
            saveTask != nil
        case .saving, .loadFailed, .saveFailed:
            true
        }
    }

    private func schedulePersist() {
        guard !isPersistenceSuspended else { return }
        let snapshot = snapshotForPersistence()
        saveTask?.cancel()
        startSaveTask(for: snapshot, delay: .milliseconds(400))
    }

    private func persistImmediately() {
        guard !isPersistenceSuspended else { return }
        let snapshot = snapshotForPersistence()
        saveTask?.cancel()
        startSaveTask(for: snapshot)
    }

    private func startSaveTask(for snapshot: [CheatSheetNote], delay: Duration? = nil) {
        let generation = beginSave()
        saveTask = Task { [weak self, persistenceWorker] in
            do {
                if let delay {
                    try await Task.sleep(for: delay)
                }

                try await persistenceWorker.save(snapshot, generation: generation)
                self?.handleSaveSuccess(for: snapshot, generation: generation)
            } catch is CancellationError {
                return
            } catch {
                self?.handleSaveFailure(error, generation: generation)
                return
            }
        }
    }

    private func persist(_ snapshot: [CheatSheetNote]) async {
        let generation = beginSave()

        do {
            try await persistenceWorker.save(snapshot, generation: generation)
            handleSaveSuccess(for: snapshot, generation: generation)
        } catch {
            handleSaveFailure(error, generation: generation)
        }
    }

    /// Marks a new save as the current one. A cancelled task may still finish its
    /// in-flight repository work, so completions carry the generation they were
    /// started with and stale ones are ignored.
    private func beginSave() -> Int {
        saveGeneration += 1
        persistenceStatus = .saving
        return saveGeneration
    }

    private func snapshotForPersistence() -> [CheatSheetNote] {
        purgeExpiredArchivedNotes()
        ensureSelectionIsValid()
        return notes
    }

    private func handleLoadFailure(_ error: Error) {
        let message = Self.storageMessage(for: error)
        persistenceStatus = .loadFailed(message)
        isPersistenceSuspended = true
        noteStoreLogger.error("Failed to load notes: \(message, privacy: .private)")
    }

    private func handleSaveSuccess(for snapshot: [CheatSheetNote], generation: Int) {
        guard generation == saveGeneration else { return }
        reloadWidgetTimelinesIfNeeded(for: snapshot)
        persistenceStatus = .saved(now())
        saveTask = nil
    }

    private func handleSaveFailure(_ error: Error, generation: Int) {
        let message = Self.storageMessage(for: error)
        noteStoreLogger.error("Failed to save notes: \(message, privacy: .private)")
        guard generation == saveGeneration else { return }
        persistenceStatus = .saveFailed(message)
        saveTask = nil
    }

    private static func storageMessage(for error: Error) -> String {
        if let localizedError = error as? LocalizedError,
           let description = localizedError.errorDescription {
            return description
        }

        return error.localizedDescription
    }

    private func reloadWidgetTimelinesIfNeeded(for notes: [CheatSheetNote]) {
        let widgetNote = Self.widgetNote(in: notes)
        guard widgetNote != lastReloadedWidgetNote else { return }

        lastReloadedWidgetNote = widgetNote
        reloadWidgetTimelines()
    }

    private static func widgetNote(in notes: [CheatSheetNote]) -> CheatSheetNote? {
        notes.widgetDisplayNote
    }

    private static func sorted(_ notes: [CheatSheetNote]) -> [CheatSheetNote] {
        notes.enumerated().sorted { lhs, rhs in
            if lhs.element.isPinned != rhs.element.isPinned {
                return lhs.element.isPinned
            }

            return lhs.offset < rhs.offset
        }.map(\.element)
    }

    private func rebuildNoteCaches() {
        activeNotes = Self.sorted(notes.filter { !$0.isArchived })
        activeNoteOrder = activeNotes.map(\.id)
        activeNoteIDs = Set(activeNoteOrder)
        noteIndexes = Dictionary(zip(notes.lazy.map(\.id), notes.indices), uniquingKeysWith: { first, _ in first })
        archivedNotes = notes.filter(\.isArchived).sorted { lhs, rhs in
            (lhs.archivedAt ?? .distantPast) > (rhs.archivedAt ?? .distantPast)
        }
    }

    @discardableResult
    private func purgeExpiredArchivedNotes() -> Bool {
        let currentDate = now()
        // `archivedNotes` is sorted newest first, so its last note is the oldest.
        let cutoff = currentDate.addingTimeInterval(-NoteTrashPolicy.retentionInterval)
        guard let oldestArchiveDate = archivedNotes.last?.archivedAt, oldestArchiveDate <= cutoff else { return false }
        let retainedNotes = Self.removingExpiredArchivedNotes(from: notes, now: currentDate)
        guard retainedNotes.count != notes.count else { return false }
        notes = retainedNotes
        return true
    }

    private func ensureSelectionIsValid() {
        guard let selectedNoteID, noteIndex(for: selectedNoteID) != nil else {
            selectedNoteID = activeNotes.first?.id ?? archivedNotes.first?.id
            return
        }
    }

    private static func removingExpiredArchivedNotes(from notes: [CheatSheetNote], now: Date) -> [CheatSheetNote] {
        let cutoff = now.addingTimeInterval(-NoteTrashPolicy.retentionInterval)
        return notes.filter { note in
            guard let archivedAt = note.archivedAt else { return true }
            return archivedAt > cutoff
        }
    }
}

actor NotePersistenceWorker {
    private let repository: any CheatSheetNoteRepository
    private var newestStartedGeneration = 0

    init(repository: any CheatSheetNoteRepository) {
        self.repository = repository
    }

    /// Writes `notes` unless a newer save already started. Actors do not run
    /// calls in arrival order, so an older snapshot must never overwrite a newer one.
    func save(_ notes: [CheatSheetNote], generation: Int) throws {
        try Task.checkCancellation()
        guard generation > newestStartedGeneration else { return }
        newestStartedGeneration = generation
        try repository.saveNotes(notes)
    }
}
