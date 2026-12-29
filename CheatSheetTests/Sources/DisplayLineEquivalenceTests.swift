import Foundation
import Testing

/// Compares the line reader with the algorithm it replaced, which split the
/// whole body by `Character.isNewline` and parsed every line.
struct DisplayLineEquivalenceTests {
    @Test(arguments: [
        "", "\n", "\n\n\n", "  \n\t\n ", "One line", "One line\n", "\nSecond", "a\rb\r\nc\n\rd\r\r\ne",
        "a\u{85}b\u{2028}c\u{2029}d\u{0B}e\u{0C}f", "a\u{84}b\u{2027}c\u{202A}d",
        "# Title", "# title\n- a", "\n\n# Title\n# Title\n- a", "Title\n- a", "# \n# Title\n- a", "- \n# Title\n- a",
        "- ", "- \n-\n* \n[ ]\n- [ ] \n- [x] \n* [X]\n#\n##", "x\nX\n- x\n[x] x", "\u{A0}\n\u{3000}\n\u{200B}\n\u{FEFF}\na",
        "\n\u{301}a\n\u{301}\r\n\u{301}", "- \u{301}\n#\u{301}\n- [x\u{301}] \n- [ ] \u{301}", "👩‍👩‍👧\n- 🇪🇸\n1️⃣", "日本\n- かな\n- [x] é", "a\0b\n\0"
    ])
    func fixedBodiesMatchTheReference(body: String) {
        expectMatchesReference(body)
    }

    @Test func randomBodiesMatchTheReference() {
        let alphabet = [
            "\n", "\n", "\n", "\r", "\r\n", "\u{85}", "\u{2028}", "\u{2029}", "\u{0B}", "\u{0C}", "\u{84}", "\u{2027}",
            " ", " ", "\t", "\u{A0}", "\u{3000}", "\u{200B}", "\u{FEFF}", "\u{301}", "\u{200D}", "\u{FE0F}",
            "#", "# ", "-", "- ", "* ", "[ ] ", "[x] ", "[X] ", "- [ ] ", "- [x] ", "[", "]", "x", "X",
            "a", "Z", "1", ".", "é", "e\u{301}", "日", "か", "ي", "👩‍👩‍👧", "🇪🇸", "Title", "# Title", "# TITLE\n"
        ]
        var generator = SeededGenerator(state: 20_261_224)

        for _ in 0..<1_500 {
            let length = Int.random(in: 0...24, using: &generator)
            expectMatchesReference((0..<length).map { _ in alphabet.randomElement(using: &generator)! }.joined())
        }
    }

    private func expectMatchesReference(_ body: String) {
        // Text from Core Data or a text view can be a bridged NSString without UTF-8 storage.
        for body in [body, ReadCountingString.make(body) as String] {
            var note = CheatSheetNote(title: "Title", body: "")
            note.body = body
            #expect(note.body.isContiguousUTF8 == body.isContiguousUTF8)
            let lines = referenceLines(body)
            let linesBelowTitle = referenceLinesBelowTitle(note)

            #expect(note.displayLines == lines, "\(body.debugDescription)")
            #expect(note.displayLinesBelowTitle == linesBelowTitle, "\(body.debugDescription)")
            #expect(note.previewLine == referencePreview(body, title: "Title"), "\(body.debugDescription)")
            #expect(body.notePreviewLine == referencePreview(body, title: nil), "\(body.debugDescription)")

            for limit in [0, 1, 2, 5] {
                let result = note.displayLinesBelowTitle(limit: limit)
                #expect(note.displayLines(limit: limit) == Array(lines.prefix(limit)), "\(body.debugDescription)")
                #expect(result.shown == Array(linesBelowTitle.prefix(limit)), "\(body.debugDescription)")
                #expect(result.hiddenCount == max(0, linesBelowTitle.count - limit), "\(body.debugDescription)")
            }
        }
    }

    private func referenceLines(_ body: String) -> [DisplayLine] {
        body.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).enumerated().compactMap { index, rawLine in
            let parsed = String(rawLine).parsedChecklistLine
            guard !parsed.text.isEmpty else { return nil }
            return DisplayLine(
                id: index,
                text: parsed.text,
                isTask: parsed.isTask,
                isComplete: parsed.isComplete,
                isHeading: parsed.isHeading
            )
        }
    }

    private func referenceLinesBelowTitle(_ note: CheatSheetNote) -> [DisplayLine] {
        let lines = referenceLines(note.body)
        guard let first = lines.first,
              first.isHeading,
              first.text.caseInsensitiveCompare(note.displayTitle) == .orderedSame else {
            return lines
        }
        return Array(lines.dropFirst())
    }

    private func referencePreview(_ body: String, title: String?) -> String {
        var hasSkippedTitleHeading = false

        for rawLine in body.split(whereSeparator: \.isNewline) {
            let parsed = String(rawLine).parsedChecklistLine
            if parsed.text.isEmpty { continue }

            if !hasSkippedTitleHeading,
               parsed.isHeading,
               let title,
               parsed.text.caseInsensitiveCompare(title) == .orderedSame {
                hasSkippedTitleHeading = true
                continue
            }

            return parsed.text
        }

        return "Empty note"
    }
}

/// Counts the characters read from a body, which does not depend on machine load.
struct DisplayLineCostTests {
    private let line = "- git switch -c feature/name\n"

    @Test func previewReadsOnlyTheFirstLines() {
        #expect(unitsRead(lineCount: 10_000) { _ = $0.previewLine } < 20 * line.count)
    }

    @Test func limitedLinesReadOnlyTheLinesShown() {
        #expect(unitsRead(lineCount: 10_000) { _ = $0.displayLines(limit: 9) } < 100 * line.count)
    }

    @Test func hiddenLinesAreCountedWithoutParsingThem() {
        let lineCount = 2_000
        let read = unitsRead(lineCount: lineCount) {
            #expect($0.displayLinesBelowTitle(limit: 10).hiddenCount == lineCount - 10)
        }

        #expect(read < 3 * lineCount * line.count)
    }

    private func unitsRead(lineCount: Int, _ body: (CheatSheetNote) -> Void) -> Int {
        let text = ReadCountingString.make("# Title\n" + String(repeating: line, count: lineCount))
        var note = CheatSheetNote(title: "Title", body: "")
        // The initializer may copy the text, and a copy counts no reads.
        note.body = text as String
        text.unitsRead = 0
        body(note)
        #expect(text.unitsRead > 0)
        return text.unitsRead
    }
}

private struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
        value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
        return value ^ (value >> 31)
    }
}

/// Bridges to a `String` that has to ask for every UTF-16 unit it reads.
private final class ReadCountingString: NSString, @unchecked Sendable {
    private var units: [UInt16] = []
    var unitsRead = 0

    static func make(_ text: String) -> ReadCountingString {
        let string = ReadCountingString()
        string.units = Array(text.utf16)
        return string
    }

    override var length: Int { units.count }

    override func character(at index: Int) -> unichar {
        unitsRead += 1
        return units[index]
    }

    override func getCharacters(_ buffer: UnsafeMutablePointer<unichar>, range: NSRange) {
        unitsRead += range.length
        for offset in 0..<range.length { buffer[offset] = units[range.location + offset] }
    }

    override func copy(with zone: NSZone? = nil) -> Any { self }
}
