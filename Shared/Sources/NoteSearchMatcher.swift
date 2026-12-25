import Foundation

/// Gives the same answer as `localizedCaseInsensitiveContains`, but searches
/// the UTF-8 bytes directly when the query and the text allow it.
struct NoteSearchMatcher {
    private let query: String
    private let locale: Locale
    private let foldedQuery: [UInt8]?
    private let kind: QueryKind

    /// Foundation compares more loosely when the first letter or digit of the
    /// query is a digit: it skips accents, and "1a" also matches "1å".
    private enum QueryKind {
        case text, digits, digitsAndText
    }

    init(query: String, locale: Locale = .current) {
        self.query = query
        self.locale = locale
        foldedQuery = Self.foldedBytes(of: query, locale: locale)
        kind = Self.kind(of: query)
    }

    func matches(_ text: String) -> Bool {
        fastMatch(in: text)
            ?? (text.range(of: query, options: .caseInsensitive, locale: locale) != nil)
    }

    /// Returns `nil` when only Foundation can decide.
    func fastMatch(in text: String) -> Bool? {
        guard let foldedQuery else { return nil }
        var text = text
        return text.withUTF8 { text in
            foldedQuery.withUnsafeBufferPointer { Self.search(for: $0, kind: kind, in: text) }
        }
    }

    private static func foldedBytes(of query: String, locale: Locale) -> [UInt8]? {
        let bytes = query.utf8.map(folded)
        guard !bytes.isEmpty, bytes.allSatisfy({ (0x20...0x7E).contains($0) }) else { return nil }
        // Turkic locales do not treat "i" and "I" as the same letter.
        if bytes.contains(UInt8(ascii: "i")),
           "I".range(of: "i", options: .caseInsensitive, locale: locale) == nil {
            return nil
        }
        return bytes
    }

    private static func kind(of query: String) -> QueryKind {
        let bytes = query.utf8
        guard let first = bytes.first(where: { isDigit($0) || folded($0) &- 0x61 < 26 }), isDigit(first) else {
            return .text
        }
        return bytes.allSatisfy(isDigit) ? .digits : .digitsAndText
    }

    @inline(__always)
    private static func isDigit(_ byte: UInt8) -> Bool {
        byte &- 0x30 < 10
    }

    /// Finds the control characters that Foundation can skip when it compares
    /// loosely. No early exit, so the compiler can check many bytes at once.
    private static func hasIgnoredControl(in text: UnsafeBufferPointer<UInt8>) -> Bool {
        var found: UInt8 = 0
        for byte in text {
            found |= (byte < 0x09 ? 1 : 0) | (byte &- 0x0E < 0x12 ? 1 : 0) | (byte == 0x7F ? 1 : 0)
        }
        return found != 0
    }

    @inline(__always)
    private static func folded(_ byte: UInt8) -> UInt8 {
        byte &- 0x41 < 26 ? byte | 0x20 : byte
    }

    private static func search(
        for query: UnsafeBufferPointer<UInt8>,
        kind: QueryKind,
        in text: UnsafeBufferPointer<UInt8>
    ) -> Bool? {
        if kind != .text, hasIgnoredControl(in: text) { return nil }
        let first = query[0]
        let firstUppercase = (0x61...0x7A).contains(first) ? first & 0xDF : first
        var index = 0
        while index < text.count {
            let byte = text[index]
            if byte >= 0x80 {
                guard kind != .digitsAndText else { return nil }
                let (scalar, length) = decodeScalar(in: text, at: index)
                if !isUnrelatedToASCII(scalar) {
                    let isInsideNumber = kind == .digits && index > 0 && isDigit(text[index - 1])
                    guard isMark(scalar), !isInsideNumber else { return nil }
                }
                index &+= length
                continue
            }
            if byte == first || byte == firstUppercase, hasMatch(for: query, in: text, at: index) {
                let end = index + query.count
                guard end < text.count, text[end] >= 0x80 else { return true }
                // A mark can join the last matched letter and undo the match.
                return isUnrelatedToASCII(decodeScalar(in: text, at: end).scalar) ? true : nil
            }
            index &+= 1
        }
        return false
    }

    @inline(__always)
    private static func hasMatch(
        for query: UnsafeBufferPointer<UInt8>,
        in text: UnsafeBufferPointer<UInt8>,
        at start: Int
    ) -> Bool {
        guard query.count <= text.count - start else { return false }
        for offset in 1..<query.count where folded(text[start + offset]) != query[offset] {
            return false
        }
        return true
    }

    /// `String` guarantees valid UTF-8, so the lead byte gives the length.
    @inline(__always)
    private static func decodeScalar(
        in text: UnsafeBufferPointer<UInt8>,
        at index: Int
    ) -> (scalar: UInt32, length: Int) {
        let lead = UInt32(text[index])
        func continuation(_ offset: Int) -> UInt32 { UInt32(text[index &+ offset] & 0x3F) }
        if lead < 0xE0 {
            return ((lead & 0x1F) << 6 | continuation(1), 2)
        }
        if lead < 0xF0 {
            return ((lead & 0x0F) << 12 | continuation(1) << 6 | continuation(2), 3)
        }
        return ((lead & 0x07) << 18 | continuation(1) << 12 | continuation(2) << 6 | continuation(3), 4)
    }

    /// Common characters that Foundation never matches to ASCII and that never
    /// join the character before them. Left out on purpose: "ß", "ſ", the Kelvin
    /// sign, ligatures, digits such as "²", "①", and "１", and the invisible
    /// characters that Foundation skips inside numbers.
    static func isUnrelatedToASCII(_ scalar: UInt32) -> Bool {
        switch scalar {
        case 0xAD, 0xB2, 0xB3, 0xB9, 0xDF, 0x149, 0x202A...0x202E:
            false
        case 0xA0...0x17E, // Latin
             0x384...0x482, 0x48A...0x52F, // Greek, Cyrillic
             0x2010...0x205E, 0x20A0...0x20BF, 0x2122, // Punctuation, currency, trademark
             0x2190...0x23FF, 0x2500...0x2775, 0x2794...0x27BF, // Arrows, math, symbols
             0x3000...0x3006, 0x3008...0x3020, 0x3030...0x3098, 0x309B...0x30FF, // Kana
             0x3400...0x9FFF, 0xAC00...0xD7A3, // Han, Hangul
             0xFF01...0xFF0F, 0xFF1A...0xFF9D, // Full-width and half-width forms
             0x1F1E6...0x1F1FF, 0x1F300...0x1F3FA, 0x1F400...0x1FAFF: // Emoji
            true
        default:
            false
        }
    }

    /// Accents, kana voice marks, and emoji joiners.
    static func isMark(_ scalar: UInt32) -> Bool {
        switch scalar {
        case 0x300...0x36F, 0x200D, 0x3099...0x309A, 0xFE0F, 0x1F3FB...0x1F3FF: true
        default: false
        }
    }
}
