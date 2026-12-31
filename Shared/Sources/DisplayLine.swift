import Foundation

public struct DisplayLine: Identifiable, Hashable, Sendable {
    public let id: Int
    public let text: String
    public let isTask: Bool
    public let isComplete: Bool
    public let isHeading: Bool
}

/// Reads lines that have text one at a time, so a caller pays only for the lines it takes.
private struct DisplayLineReader: Sequence, IteratorProtocol {
    private let body: String
    private var position: String.Index
    private var nextID = 0
    private var peeked: DisplayLine?

    init(_ body: String, skippingLeadingTitle title: String? = nil) {
        self.body = body
        position = body.startIndex

        guard let title, let first = next() else { return }
        let repeatsTitle = first.isHeading && first.text.caseInsensitiveCompare(title) == .orderedSame
        peeked = repeatsTitle ? nil : first
    }

    mutating func next() -> DisplayLine? {
        if let line = peeked {
            peeked = nil
            return line
        }

        while let line = body.utf8.nextNonBlankLine(from: position) {
            let id = nextID + line.blankLinesBefore
            position = line.end
            nextID = id + 1

            let parsed = String(body[line.range]).parsedChecklistLine
            guard !parsed.text.isEmpty else { continue }
            return DisplayLine(
                id: id,
                text: parsed.text,
                isTask: parsed.isTask,
                isComplete: parsed.isComplete,
                isHeading: parsed.isHeading
            )
        }

        position = body.endIndex
        return nil
    }

    var unreadCount: Int {
        let unread = body.utf8[position...]
        let count = unread.withContiguousStorageIfAvailable { $0.countLinesWithText() }
            ?? unread.countLinesWithText()
        return peeked == nil ? count : count + 1
    }
}

private extension Collection where Element == UInt8 {
    /// The first line break at or after `start`, or an empty range at the end.
    ///
    /// Unicode never joins a newline to another character, except CR to LF, so
    /// the bytes give the same lines as `Character.isNewline`.
    func firstLineBreak(from start: Index) -> Range<Index> {
        var position = start

        while position < endIndex {
            let next = index(after: position)
            switch self[position] {
            case 0x0A...0x0C:
                return position..<next
            case 0x0D:
                let isCRLF = next < endIndex && self[next] == 0x0A
                return position..<(isCRLF ? index(after: next) : next)
            case 0xC2 where self[next] == 0x85:
                return position..<index(after: next)
            case 0xE2 where self[next] == 0x80:
                let last = index(after: next)
                if self[last] == 0xA8 || self[last] == 0xA9 {
                    return position..<index(after: last)
                }
            default:
                break
            }
            position = next
        }

        return endIndex..<endIndex
    }

    /// The next line that has more than spaces and tabs.
    func nextNonBlankLine(from start: Index) -> (range: Range<Index>, end: Index, blankLinesBefore: Int)? {
        var start = start
        var blankLines = 0

        while start < endIndex {
            let lineBreak = firstLineBreak(from: start)
            let range = start..<lineBreak.lowerBound
            if !self[range].allSatisfy({ $0 == 0x20 || $0 == 0x09 }) {
                return (range, lineBreak.upperBound, blankLines)
            }
            start = lineBreak.upperBound
            blankLines += 1
        }

        return nil
    }

    func countLinesWithText() -> Int {
        var count = 0
        var start = startIndex

        while let line = nextNonBlankLine(from: start) {
            if self[line.range].hasDisplayText { count += 1 }
            start = line.end
        }

        return count
    }

    /// `parsedChecklistLine` decides, unless a byte can only be text: an ASCII
    /// letter other than the "x" of a marker, or part of a character from a range
    /// that has no Unicode spaces, such as an accented letter or an emoji.
    private var hasDisplayText: Bool {
        let hasCertainText = contains { byte in
            switch byte {
            case 0x58, 0x78: false
            case 0x41...0x5A, 0x61...0x7A, 0xC3...0xE0, 0xE4...0xEE, 0xF0...0xF4: true
            default: false
            }
        }
        return hasCertainText || !String(decoding: self, as: UTF8.self).parsedChecklistLine.text.isEmpty
    }
}

public extension CheatSheetNote {
    var displayLines: [DisplayLine] {
        displayLines(limit: .max)
    }

    func displayLines(limit: Int) -> [DisplayLine] {
        guard limit > 0 else { return [] }
        return Array(DisplayLineReader(body).prefix(limit))
    }

    /// Lines for a view that already shows `displayTitle` above them, without
    /// a leading heading that only repeats that title.
    var displayLinesBelowTitle: [DisplayLine] {
        displayLinesBelowTitle(limit: .max).shown
    }

    /// The first `limit` lines of `displayLinesBelowTitle`, and how many more there are.
    func displayLinesBelowTitle(limit: Int) -> (shown: [DisplayLine], hiddenCount: Int) {
        var reader = DisplayLineReader(body, skippingLeadingTitle: displayTitle)
        var shown: [DisplayLine] = []

        while shown.count < limit, let line = reader.next() {
            shown.append(line)
        }

        return (shown, reader.unreadCount)
    }
}

public extension String {
    var notePreviewLine: String {
        notePreviewLine(skippingLeadingTitle: nil)
    }

    /// The row subtitle for this body.
    ///
    /// Pass the note's title to skip a leading heading that merely repeats it.
    /// Opening a note with `# <its own title>` is the natural thing to write --
    /// both shipped starter notes do it -- and without this the row renders the
    /// same string twice, which reads as placeholder data. Only an exact match
    /// is skipped, so a heading that carries real information is still shown.
    func notePreviewLine(skippingLeadingTitle title: String?) -> String {
        var reader = DisplayLineReader(self, skippingLeadingTitle: title)
        return reader.next()?.text
            ?? String(localized: "note.previewEmpty", defaultValue: "Empty note")
    }

    private static let completedTaskMarkers = ["- [x] ", "* [x] ", "[x] ", "- [X] ", "* [X] ", "[X] "]
    private static let openTaskMarkers = ["- [ ] ", "* [ ] ", "[ ] ", "- ", "* "]

    var parsedChecklistLine: (text: String, isTask: Bool, isComplete: Bool, isHeading: Bool) {
        var line = trimmingCharacters(in: .whitespacesAndNewlines)
        var isComplete = false
        var isTask = false
        var isHeading = false

        if line.hasPrefix("#") {
            isHeading = true
            // Strip only the LEADING hashes. trimmingCharacters(in:) works on both
            // ends, which silently ate the trailing "#" of headings like "# C#"
            // and "# F#" -- on a developer cheat sheet those are content.
            line = String(line.drop(while: { $0 == "#" })).trimmingCharacters(in: .whitespaces)
        }

        if let marker = Self.completedTaskMarkers.first(where: { line.hasPrefix($0) }) {
            isComplete = true
            isTask = true
            line.removeFirst(marker.count)
        } else {
            if let marker = Self.openTaskMarkers.first(where: { line.hasPrefix($0) }) {
                isTask = true
                line.removeFirst(marker.count)
            }
        }

        return (line.trimmingCharacters(in: .whitespacesAndNewlines), isTask, isComplete, isHeading)
    }
}
