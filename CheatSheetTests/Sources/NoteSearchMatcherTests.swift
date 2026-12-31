import Foundation
import Testing

/// Serialized because Foundation can give wrong answers when threads search in different locales at once.
@Suite(.serialized)
struct NoteSearchMatcherTests {
    private static let locales = ["en_US", "es_ES", "tr_TR", "az_AZ", "lt_LT", "trv_TW", "el_GR", "ja_JP"]
        .map(Locale.init(identifier:))

    private static func foundationMatches(_ text: String, _ query: String, _ locale: Locale) -> Bool {
        text.range(of: query, options: .caseInsensitive, locale: locale) != nil
    }

    private static func scalars(_ text: String) -> String {
        text.unicodeScalars.map { String($0.value, radix: 16) }.joined(separator: " ")
    }

    @Test(arguments: [
        ("Title", "title"), ("title", "TITLE"), ("title", "titles"), ("", "a"), ("aab", "ab"),
        ("I", "i"), ("i", "I"), ("\u{130}", "i"), ("\u{131}", "I"), ("i\u{307}", "i"), ("xI", "xi"),
        ("\u{212A}", "k"), ("\u{17F}", "s"), ("cafe\u{301}", "cafe"), ("caf\u{E9}", "cafe"), ("caf\u{E9}", "caf"),
        ("cafe\u{301}", "caf"), ("e\u{301} e", "e"), ("e", "e\u{301}"), ("\u{E9}", "e\u{301}"),
        ("a\r\nb", "a\r\nb"), ("a\r\nb", "a\nb"), ("a\r\nb", "b"), ("a\r\n", "a"),
        ("stra\u{DF}e", "strasse"), ("strasse", "stra\u{DF}e"), ("\u{DF}", "s"), ("\u{1E9E}", "ss"),
        ("\u{FB01}le", "file"), ("\u{FB01}le", "f"), ("\u{FB01}le", "le"), ("\u{149}", "n"), ("\u{1F0}", "j"),
        ("\u{B9}", "1"), ("\u{2460}", "1"), ("\u{661}", "1"), ("\u{FF11}", "1"), ("1\u{FE0F}\u{20E3}", "1"),
        ("1\u{301}", "1"), ("\u{600}1", "1"), ("a\u{338}=b", "="), ("\u{2260}", "="), ("\u{37E}", ";"),
        ("docker\u{8D77}\u{52D5}", "docker"), ("k\u{200D}x", "k"), ("x\u{1F3FD}", "x"), ("a\u{0}b", "a"), ("ab", "b\u{0}"),
        ("9\u{307};", "9;"), ("9\u{E5}", "9a"), ("1\u{130}", "1i"), ("a9\u{E5}", "a9a"), ("x\u{301}.1", ".1"),
        ("80\u{301}80", "8080"), ("80\u{FE0F}80", "8080"), ("80\u{AD}80", "8080"), ("80\u{202C}80", "8080"),
        ("80\u{E9}80", "8080"), ("caf\u{E9} 8080", "8080"), ("1\u{2019}", "1'"), ("1\u{A0}a", "1 a"), ("1\u{2122}", "1tm"),
        ("\u{2192} 80\u{1B}80", "8080"), ("\u{E9} 2\u{1}1", "21"), ("80\u{0}80 \u{2192}", "8080"),
        ("\u{E9} 80\u{7F}80", "8080"), ("1\u{1B}\u{367}\u{354}", "1"), ("0I\u{0}\u{364}\u{355}", "0I")
    ])
    func matchesLikeFoundation(text: String, query: String) {
        for locale in Self.locales {
            #expect(
                NoteSearchMatcher(query: query, locale: locale).matches(text)
                    == Self.foundationMatches(text, query, locale),
                "\(locale.identifier): \(Self.scalars(query)) in \(Self.scalars(text))"
            )
        }
        #expect(NoteSearchMatcher(query: query).matches(text) == text.localizedCaseInsensitiveContains(query))
    }

    @Test func randomTextMatchesLikeFoundation() {
        let common = Array("aeiIkKsSfFnjtx019 .-;`='<\n\r".unicodeScalars)
        let digits = Array("112a.".unicodeScalars)
        let rare = Array("""
        \u{E9}\u{F1}\u{130}\u{131}\u{416}\u{3A9}\u{3C3}\u{4E2D}\u{304B}\u{30AC}\u{D79D}\u{2192}\u{2014}\u{2260}\u{1F600}\u{1F469}\
        \u{301}\u{307}\u{338}\u{345}\u{34F}\u{200D}\u{3099}\u{FE0F}\u{1F3FD}\
        \u{DF}\u{1E9E}\u{17F}\u{212A}\u{FB01}\u{FB06}\u{149}\u{1F0}\u{B2}\u{2460}\u{FF11}\u{661}\u{37E}\u{1FEF}\u{600}\u{200C}\u{0}\u{1B}\u{7F}\u{AD}\u{202C}
        """.unicodeScalars)
        var random = SeededGenerator(state: 20_261_224)
        var fastAnswers = 0

        for index in 0..<60_000 {
            let plain = index % 4 == 0 ? digits : common
            func string(_ length: ClosedRange<Int>, rarePercent: Int) -> String {
                var view = String.UnicodeScalarView()
                for _ in 0..<Int.random(in: length, using: &random) {
                    let pool = Int.random(in: 0..<100, using: &random) < rarePercent ? rare : plain
                    view.append(pool[Int.random(in: 0..<pool.count, using: &random)])
                }
                return String(view)
            }
            let text = string(0...14, rarePercent: index % 3 * 15)
            let query = string(1...3, rarePercent: index % 10 == 0 ? 30 : 0)
            let locale = Self.locales[index % Self.locales.count]
            let matcher = NoteSearchMatcher(query: query, locale: locale)
            if matcher.fastMatch(in: text) != nil { fastAnswers += 1 }
            guard matcher.matches(text) != Self.foundationMatches(text, query, locale) else { continue }
            Issue.record("\(locale.identifier): \(Self.scalars(query)) in \(Self.scalars(text))")
        }

        #expect(fastAnswers > 30_000)
    }

    /// Proves the character lists against the Foundation of the system under test.
    @Test func everyFastCharacterIsNeutralInFoundation() {
        let locale = Locale(identifier: "en_US")
        let all = (UInt32(0x80)...0x1FFFF).compactMap(Unicode.Scalar.init)
        let unrelated = all.filter { NoteSearchMatcher.isUnrelatedToASCII($0.value) }
        let marks = all.filter { NoteSearchMatcher.isMark($0.value) }
        #expect(unrelated.count > 40_000)

        var joined = String.UnicodeScalarView()
        for scalar in unrelated + marks {
            joined.append("\u{4E2D}")
            joined.append(scalar)
        }
        let text = String(joined)
        for byte in UInt8(0x20)...0x7E {
            let query = String(UnicodeScalar(byte))
            #expect(!Self.foundationMatches(text, query, locale), "\(query)")
        }
        for query in ["ss", "ff", "fi", "fl", "st", "'n", "tm", "no"] {
            #expect(!Self.foundationMatches(text, query, locale), "\(query)")
        }

        // Foundation skips some characters inside numbers.
        let split = unrelated.map { "1\($0)2\u{4E2D}" }.joined()
        #expect(!Self.foundationMatches(split, "12", locale))

        for scalar in unrelated {
            let character = String(Character(scalar))
            for query in ["e", "1"] where !Self.foundationMatches(query + character, query, locale)
                || !Self.foundationMatches(character + query, query, locale) {
                Issue.record("\(Self.scalars(character)) hides \(query)")
            }
        }
        for scalar in marks {
            let character = String(Character(scalar))
            for query in ["e", "1"] where !Self.foundationMatches("x" + character + query, query, locale) {
                Issue.record("\(Self.scalars(character)) hides \(query)")
            }
        }
    }

    @Test(arguments: [
        "- git switch -c feature/1\n- [ ] Check the build",
        "Use caf\u{E9} mode \u{2192} step 2",
        "Contrase\u{F1}a del cami\u{F3}n, cafe\u{301}",
        "\u{8A2D}\u{5B9A}\u{306E}\u{624B}\u{9806} \u{30D3}\u{30EB}\u{30C9}",
        "\u{1F680} \u{2764}\u{FE0F} \u{1F469}\u{200D}\u{1F4BB} \u{1F44D}\u{1F3FD} \u{2705}"
    ])
    func everydayTextTakesTheFastPath(text: String) {
        #expect(NoteSearchMatcher(query: "zzqx", locale: Locale(identifier: "es_ES")).fastMatch(in: text) == false)
        #expect(NoteSearchMatcher(query: "8080", locale: Locale(identifier: "tr_TR")).fastMatch(in: text) == false)
    }

    @Test func turkicLocalesLeaveTheLetterIToFoundation() {
        #expect(NoteSearchMatcher(query: "git", locale: Locale(identifier: "tr_TR")).fastMatch(in: "GIT") == nil)
        #expect(NoteSearchMatcher(query: "git", locale: Locale(identifier: "en_US")).fastMatch(in: "GIT") == true)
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
