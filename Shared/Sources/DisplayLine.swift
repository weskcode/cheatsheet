import Foundation

public struct DisplayLine: Identifiable, Hashable, Sendable {
    public let id: Int
    public let text: String
    public let isTask: Bool
    public let isComplete: Bool
    public let isHeading: Bool
}

public extension CheatSheetNote {
    var displayLines: [DisplayLine] {
        displayLines(limit: .max)
    }

    func displayLines(limit: Int) -> [DisplayLine] {
        guard limit > 0 else { return [] }

        var lines: [DisplayLine] = []

        for (index, rawLine) in body
            .split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
            .enumerated() {
            guard lines.count < limit else { break }
            let parsed = String(rawLine).parsedChecklistLine
            guard !parsed.text.isEmpty else { continue }
            lines.append(DisplayLine(
                id: index,
                text: parsed.text,
                isTask: parsed.isTask,
                isComplete: parsed.isComplete,
                isHeading: parsed.isHeading
            ))
        }

        return lines
    }

    /// Lines for a view that already shows `displayTitle` above them, without
    /// a leading heading that only repeats that title.
    var displayLinesBelowTitle: [DisplayLine] {
        let lines = displayLines
        guard let first = lines.first,
              first.isHeading,
              first.text.caseInsensitiveCompare(displayTitle) == .orderedSame else {
            return lines
        }
        return Array(lines.dropFirst())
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
        var hasSkippedTitleHeading = false

        for rawLine in split(whereSeparator: \.isNewline) {
            let parsed = String(rawLine).parsedChecklistLine
            let text = parsed.text
            if text.isEmpty { continue }

            if !hasSkippedTitleHeading,
               parsed.isHeading,
               let title,
               text.caseInsensitiveCompare(title) == .orderedSame {
                hasSkippedTitleHeading = true
                continue
            }

            return text
        }

        return String(localized: "note.previewEmpty", defaultValue: "Empty note")
    }

    private static let completedTaskMarkers = ["- [x] ", "* [x] ", "[x] ", "- [X] ", "* [X] ", "[X] "]
    private static let openTaskMarkers = ["- [ ] ", "* [ ] ", "[ ] ", "- ", "* "]

    /// The first line with content, without its Markdown markers, as a note title.
    var quickCaptureTitle: String? {
        split(whereSeparator: \.isNewline)
            .lazy
            .filter { !Self.isFenceOrRule($0) }
            .map { Self.unwrapped(String($0).parsedChecklistLine.text) }
            .first { !$0.isEmpty }
            .map { String($0.prefix(64)) }
    }

    /// The Markdown body for Quick Capture text saved under `title`. A single
    /// line becomes a heading and a list item.
    func quickCaptureBody(title: String) -> String {
        if contains(where: \.isNewline) || trimmingCharacters(in: .whitespaces).hasPrefix("#") {
            return self
        }

        return "# \(title)\n\(parsedChecklistLine.isTask ? "" : "- ")\(self)"
    }

    private static func isFenceOrRule(_ line: Substring) -> Bool {
        let line = line.trimmingCharacters(in: .whitespaces)
        // A one-line ```code``` span is content, not a fence.
        return line.hasPrefix("```") && !line.dropFirst(3).contains("```") || line.allSatisfy { "-*_`".contains($0) }
    }

    /// Removes emphasis or code marks only when they wrap the whole text, so
    /// a trailing "#" or "*" that is content survives.
    private static func unwrapped(_ text: String) -> String {
        for mark in ["```", "**", "`", "*"] where text.count > mark.count * 2 && text.hasPrefix(mark) && text.hasSuffix(mark) {
            let inner = String(text.dropFirst(mark.count).dropLast(mark.count))
            if !inner.contains(mark), inner == inner.trimmingCharacters(in: .whitespaces) {
                return inner
            }
        }
        return text
    }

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

        // Trimming drops a marker's trailing space when nothing follows it.
        let padded = line + " "
        if let marker = Self.completedTaskMarkers.first(where: { padded.hasPrefix($0) }) {
            isComplete = true
            isTask = true
            line = String(padded.dropFirst(marker.count))
        } else if let marker = Self.openTaskMarkers.first(where: { padded.hasPrefix($0) }) {
            isTask = true
            line = String(padded.dropFirst(marker.count))
        }

        return (line.trimmingCharacters(in: .whitespacesAndNewlines), isTask, isComplete, isHeading)
    }
}
