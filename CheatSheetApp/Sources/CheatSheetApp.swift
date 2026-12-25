import SwiftUI

#if os(macOS)
/// Blocks app termination just long enough to flush any pending debounced
/// save. Without this, quitting right after typing can race the 400ms save
/// debounce and drop the last edit burst -- SwiftUI's `scenePhase` alone only
/// fires on backgrounding, not on quit.
@MainActor
final class CheatSheetAppDelegate: NSObject, NSApplicationDelegate {
    var store: NoteStore?

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let store else { return .terminateNow }
        Task {
            await store.flushPendingChanges()
            let shouldQuit = store.saveFailureMessage.map(Self.confirmQuit) ?? true
            NSApplication.shared.reply(toApplicationShouldTerminate: shouldQuit)
        }
        return .terminateLater
    }

    private static func confirmQuit(afterSaveFailure message: String) -> Bool {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = String(localized: "persistence.title.saveFailed", defaultValue: "Changes are not being saved")
        alert.informativeText = String(
            localized: "persistence.saveFailed.suffix",
            defaultValue: "\(message) Recent edits are only in memory."
        )
        // AppKit only assigns Escape by itself when it recognizes the button title.
        alert.addButton(withTitle: String(localized: "persistence.quit.cancel", defaultValue: "Cancel"))
            .keyEquivalent = "\u{1b}"
        alert.addButton(withTitle: String(localized: "persistence.quit.anyway", defaultValue: "Quit Anyway"))
            .hasDestructiveAction = true
        // A Dock or logout quit can arrive while another app is in front.
        NSApp.activate(ignoringOtherApps: true)
        return alert.runModal() == .alertSecondButtonReturn
    }
}
#endif

@main
struct CheatSheetApp: App {
    @AppStorage("showMenuBarQuickAccess") private var showMenuBarQuickAccess = true
    @State private var store: NoteStore
    #if os(macOS)
    @NSApplicationDelegateAdaptor(CheatSheetAppDelegate.self) private var appDelegate
    #endif

    init() {
        CheatSheetLaunchEnvironment.applyLaunchOverrides()
        let store = NoteStore(repository: CheatSheetLaunchEnvironment.makeRepository())
        _store = State(wrappedValue: store)
        #if os(macOS)
        appDelegate.store = store
        #endif
    }

    var body: some Scene {
        #if os(macOS)
        Window("CheatSheet", id: "main") {
            ContentView(store: store)
                .frame(minWidth: AppDesign.windowMinimumWidth, minHeight: AppDesign.windowMinimumHeight)
        }
        .defaultSize(width: 980, height: 680)
        .defaultPosition(.center)
        .windowResizability(.contentMinSize)
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unifiedCompact)
        .commands {
            SidebarCommands()
        }

        Settings {
            SettingsView()
        }

        MenuBarExtra("CheatSheet", systemImage: "note.text", isInserted: $showMenuBarQuickAccess) {
            MenuBarQuickAccessScene(store: store)
        }
        .menuBarExtraStyle(.window)
        #else
        WindowGroup {
            ContentView(store: store)
        }
        #endif
    }
}
