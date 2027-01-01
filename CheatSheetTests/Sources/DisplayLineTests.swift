import Testing

struct DisplayLineTests {
    @Test func parsesHeadingLine() {
        let parsed = "# Git Flow".parsedChecklistLine

        #expect(parsed.text == "Git Flow")
        #expect(parsed.isHeading)
        #expect(parsed.isTask == false)
        #expect(parsed.isComplete == false)
    }

    @Test func headingKeepsTrailingHashInLanguageNames() {
        // Regression: trimmingCharacters(in:) trimmed both ends, so "# C#"
        // rendered as "C" in both the editor and the widget.
        #expect("# C#".parsedChecklistLine.text == "C#")
        #expect("# F#".parsedChecklistLine.text == "F#")
        #expect("# C# vs F#".parsedChecklistLine.text == "C# vs F#")
    }

    @Test func headingStripsOnlyLeadingHashes() {
        let parsed = "## Objective-C".parsedChecklistLine

        #expect(parsed.text == "Objective-C")
        #expect(parsed.isHeading)
        #expect(parsed.isTask == false)
    }

    @Test func previewSkipsAHeadingThatOnlyRepeatsTheTitle() {
        // Both shipped starter notes open with "# <their own title>"; without
        // this the row rendered the same string as title and subtitle.
        let note = CheatSheetNote(title: "Git Flow", body: "# Git Flow\n- git status")

        #expect(note.previewLine == "git status")
    }

    @Test func previewKeepsAHeadingThatCarriesNewInformation() {
        let note = CheatSheetNote(title: "Git Flow", body: "# Before you push\n- git status")

        #expect(note.previewLine == "Before you push")
    }

    @Test func previewSkipsOnlyTheFirstTitleHeading() {
        let note = CheatSheetNote(title: "Git Flow", body: "# Git Flow\n# Git Flow\n- git status")

        #expect(note.previewLine == "Git Flow")
    }

    @Test func parsesCompleteTaskLine() {
        let parsed = "- [x] Run build".parsedChecklistLine

        #expect(parsed.text == "Run build")
        #expect(parsed.isTask)
        #expect(parsed.isComplete)
        #expect(parsed.isHeading == false)
    }

    @Test func parsesPlainBulletAsOpenTask() {
        let parsed = "- Add tests".parsedChecklistLine

        #expect(parsed.text == "Add tests")
        #expect(parsed.isTask)
        #expect(parsed.isComplete == false)
        #expect(parsed.isHeading == false)
    }

    @Test func parsesPlainLineAsReminderText() {
        let parsed = "Plain lines show as simple reminder text.".parsedChecklistLine

        #expect(parsed.text == "Plain lines show as simple reminder text.")
        #expect(parsed.isTask == false)
        #expect(parsed.isComplete == false)
        #expect(parsed.isHeading == false)
    }

    @Test func displayLinesSkipEmptyLinesAndPreserveSourceLineIDs() throws {
        let note = CheatSheetNote(
            title: "Release",
            body: """
            # Release

            - [ ] Run tests
            - Ship
            """
        )

        let heading = try #require(note.displayLines.first)
        let task = try #require(note.displayLines.dropFirst().first)

        #expect(note.displayLines.count == 3)
        #expect(heading.id == 0)
        #expect(heading.text == "Release")
        #expect(task.id == 2)
        #expect(task.text == "Run tests")
    }

    @Test func linesBelowTitleSkipOnlyAHeadingThatRepeatsTheTitle() {
        let repeating = CheatSheetNote(title: "Git Rescue", body: "# git rescue\n- git stash -u")
        let informative = CheatSheetNote(title: "Git Rescue", body: "# Before you push\n- git stash -u")
        let plainFirstLine = CheatSheetNote(title: "Git Rescue", body: "Git Rescue\n- git stash -u")

        #expect(repeating.displayLinesBelowTitle.map(\.text) == ["git stash -u"])
        #expect(informative.displayLinesBelowTitle.map(\.text) == ["Before you push", "git stash -u"])
        #expect(plainFirstLine.displayLinesBelowTitle.map(\.text) == ["Git Rescue", "git stash -u"])
    }

    @Test func linesBelowTitleHandleUntitledAndTitleOnlyNotes() {
        let untitledTitle = CheatSheetNote(title: "  ", body: "").displayTitle
        let untitled = CheatSheetNote(title: "  ", body: "# \(untitledTitle)\n- Item")
        let titleOnly = CheatSheetNote(title: "Release", body: "# Release")

        #expect(untitled.displayLinesBelowTitle.map(\.text) == ["Item"])
        #expect(titleOnly.displayLinesBelowTitle.isEmpty)
    }

    @Test func previewLineFallsBackForEmptyNotes() {
        #expect("\n  \n".notePreviewLine == "Empty note")
    }

    @Test func displayLinesCanStopAfterRequestedLimit() {
        let note = CheatSheetNote(
            title: "Limit",
            body: """
            # First
            - Second
            - Third
            """
        )

        let lines = note.displayLines(limit: 2)

        #expect(lines.map(\.text) == ["First", "Second"])
    }

    @Test(arguments: ["- ", "-", "* ", "- [ ] ", "- [ ]", "[ ]", "- [x] ", "* [X]"])
    func bareMarkerHasNoText(line: String) {
        #expect(line.parsedChecklistLine.text.isEmpty)
    }

    @Test func markerWithoutASpaceStaysContent() {
        #expect("-n flag".parsedChecklistLine.text == "-n flag")
        #expect("---".parsedChecklistLine.text == "---")
    }

    @Test func previewSkipsTheEmptyBulletOfANewNote() {
        #expect("# New Cheat Sheet\n- ".notePreviewLine(skippingLeadingTitle: "New Cheat Sheet") == "Empty note")
    }

    @Test(arguments: [
        ("Learn C#", "Learn C#"),
        ("ls *.swift *", "ls *.swift *"),
        ("# C# vs F#", "C# vs F#"),
        ("- [ ] Run tests", "Run tests"),
        ("**Deploy**", "Deploy"),
        ("`git status`", "git status"),
        ("*args and **kwargs*", "*args and **kwargs*"),
        ("\n- \nSecond line", "Second line"),
        ("```bash\nls -la\n```", "ls -la"),
        ("---\nDeploy", "Deploy"),
        ("```git status```", "git status")
    ])
    func quickCaptureTitleKeepsContent(text: String, title: String) {
        #expect(text.quickCaptureTitle == title)
    }

    @Test(arguments: [
        ("milk", "- milk"),
        ("- milk", "- milk"),
        ("* milk", "* milk"),
        ("- [ ] milk", "- [ ] milk"),
        ("[x] milk", "[x] milk"),
    ])
    func quickCaptureBodyAddsOneListMarker(text: String, line: String) {
        #expect(text.quickCaptureBody(title: "Note") == "# Note\n\(line)")
    }

    @Test(arguments: ["# Heading", "one\ntwo"])
    func quickCaptureBodyKeepsHeadingsAndMultipleLines(text: String) {
        #expect(text.quickCaptureBody(title: "Note") == text)
    }

    @Test func quickCaptureTitleIsNilForMarkersOnlyAndCappedAt64() {
        #expect("- [ ] \n# ".quickCaptureTitle == nil)
        #expect(String(repeating: "a", count: 80).quickCaptureTitle?.count == 64)
    }
}
