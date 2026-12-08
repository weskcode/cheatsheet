import SwiftUI

/// Reads the note's binding in its own body, so a keystroke updates this view
/// and not the whole `ContentView`.
struct NoteEditorDetail: View {
    #if os(iOS)
    // Optional guidance yields to short layouts and to the space larger text needs.
    @ScaledMetric(relativeTo: .body) private var widgetHintMinimumHeight: CGFloat = 480
    #endif
    @AppStorage("showWidgetHints") private var showWidgetHints = true
    let store: NoteStore
    let noteID: CheatSheetNote.ID

    var body: some View {
        if let note = store.binding(for: noteID) {
            #if os(iOS)
            GeometryReader { geometry in
                editorContent(
                    note: note,
                    hasRoomForHint: geometry.size.height >= widgetHintMinimumHeight
                )
            }
            #else
            editorContent(note: note, hasRoomForHint: true)
            #endif
        }
    }

    private func editorContent(note: Binding<CheatSheetNote>, hasRoomForHint: Bool) -> some View {
        VStack(alignment: .leading, spacing: AppDesign.panelSpacing) {
            if showWidgetHints, !note.wrappedValue.isPinned, hasRoomForHint {
                WidgetSetupHintView {
                    store.setPinned(noteID)
                } hideAction: {
                    showWidgetHints = false
                }
            }

            EditorView(note: note) {
                store.setPinned(noteID)
            }
        }
        // Without a minimum width, the Mac window sizes itself for the hint at
        // zero width, where its wrapped text needs about 770 points of height.
        .frame(minWidth: AppDesign.editorMinimumWidthForCurrentPlatform)
        .padding(AppDesign.contentPadding)
    }
}

private struct WidgetSetupHintView: View {
    let pinAction: () -> Void
    let hideAction: () -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            horizontalLayout
            verticalLayout
        }
        .padding(AppDesign.panelPadding)
        .background(.regularMaterial, in: .rect(cornerRadius: AppDesign.controlCornerRadius))
        .accessibilityElement(children: .contain)
    }

    private var horizontalLayout: some View {
        HStack(spacing: 12) {
            title

            message

            Spacer()

            actions
        }
    }

    private var verticalLayout: some View {
        VStack(alignment: .leading, spacing: 12) {
            title
            message
            actions
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var title: some View {
        Label("Ready for the widget", systemImage: "pin")
            .font(.headline)
    }

    private var message: some View {
        Text("Pin this note to keep it available in your widget.")
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var actions: some View {
        HStack(spacing: 8) {
            Button("Hide", action: hideAction)

            Button("Pin", systemImage: "pin", action: pinAction)
                .glassCompatibleButtonStyle(prominent: true)
        }
    }
}
