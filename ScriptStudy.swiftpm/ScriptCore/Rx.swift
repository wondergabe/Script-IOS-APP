import Foundation

/// A thin wrapper over `NSRegularExpression`, so each pattern reads the same as in the web app's JavaScript.
/// ICU (what NSRegularExpression uses) supports lookbehind, which Swift's own `Regex` does not on iOS 17.
struct Rx {
    let re: NSRegularExpression

    init(_ pattern: String, ignoreCase: Bool = false, multiline: Bool = false) {
        var options: NSRegularExpression.Options = []
        if ignoreCase { options.insert(.caseInsensitive) }
        if multiline { options.insert(.anchorsMatchLines) }
        // Patterns are compile-time constants covered by tests, so a bad one is a programmer error.
        re = try! NSRegularExpression(pattern: pattern, options: options)
    }

    private func whole(_ s: String) -> NSRange { NSRange(s.startIndex..<s.endIndex, in: s) }

    func test(_ s: String) -> Bool { re.firstMatch(in: s, range: whole(s)) != nil }

    /// Replaces every match with literal text.
    func replace(_ s: String, _ with: String) -> String {
        re.stringByReplacingMatches(in: s, range: whole(s), withTemplate: NSRegularExpression.escapedTemplate(for: with))
    }

    /// Capture groups of the first match (index 0 is the whole match); nil when nothing matches.
    func exec(_ s: String) -> [String?]? {
        re.firstMatch(in: s, range: whole(s)).map { groups($0, in: s) }
    }

    func firstRange(_ s: String) -> Range<String.Index>? {
        re.firstMatch(in: s, range: whole(s)).flatMap { Range($0.range, in: s) }
    }

    /// Capture groups of every match.
    func matches(_ s: String) -> [[String?]] {
        re.matches(in: s, range: whole(s)).map { groups($0, in: s) }
    }

    /// Splits like JavaScript's `String.prototype.split(regex)`: empty strings at the ends are kept.
    func split(_ s: String) -> [String] {
        var out: [String] = []
        var start = s.startIndex
        for m in re.matches(in: s, range: whole(s)) {
            guard let r = Range(m.range, in: s), !r.isEmpty else { continue }
            out.append(String(s[start..<r.lowerBound]))
            start = r.upperBound
        }
        out.append(String(s[start...]))
        return out
    }

    private func groups(_ m: NSTextCheckingResult, in s: String) -> [String?] {
        (0..<m.numberOfRanges).map { i in Range(m.range(at: i), in: s).map { String(s[$0]) } }
    }
}

extension String {
    /// JavaScript's `trim()`.
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    /// Leading spaces; screenplay indentation is spaces only.
    var indent: Int { prefix { $0 == " " }.count }
    /// Runs of whitespace become one space.
    var collapsedSpaces: String { Rx.spaces.replace(self, " ") }
}

extension Rx {
    static let spaces = Rx(#"\s+"#)
    static let sceneHeading = Rx(#"^\s*(INT|EXT|I/E|INT\.?\s*/\s*EXT)[.\s/]"#)
    static let establishing = Rx(#"^EST[.\s]"#, ignoreCase: true)
}
