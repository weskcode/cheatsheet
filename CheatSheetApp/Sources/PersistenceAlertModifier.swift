#if os(iOS)
import SwiftUI

/// Reads `persistenceStatus` in its own body, so status changes during saves
/// update this modifier and not the whole `ContentView`.
struct PersistenceAlertModifier: ViewModifier {
    let store: NoteStore
    let isShowingOnboarding: Bool
    @Binding var isPresented: Bool

    func body(content: Content) -> some View {
        content
            .alert(title, isPresented: $isPresented) {
                Button("Try Again", action: retry)
                if !store.isPersistenceSuspended {
                    Button("OK", role: .cancel) {}
                }
            } message: {
                Text(message)
            }
            .onChange(of: store.persistenceStatus) { _, newStatus in
                if !isShowingOnboarding {
                    isPresented = newStatus.isFailure
                }
            }
    }

    private func retry() {
        store.retry()
        if store.isPersistenceSuspended {
            Task { @MainActor in
                isPresented = true
            }
        }
    }

    private var title: String {
        store.isPersistenceSuspended
            ? String(localized: "persistence.title.loadFailed", defaultValue: "Notes could not be opened")
            : String(localized: "persistence.title.saveFailed", defaultValue: "Changes are not being saved")
    }

    private var message: String {
        switch store.persistenceStatus {
        case let .loadFailed(message):
            String(
                localized: "persistence.loadFailed.retryable",
                defaultValue: "\(message) Editing is paused so your stored notes are not overwritten."
            )
        case let .saveFailed(message):
            String(
                localized: "persistence.saveFailed.suffix",
                defaultValue: "\(message) Recent edits are only in memory."
            )
        case .ready, .saving, .saved:
            ""
        }
    }
}
#endif
