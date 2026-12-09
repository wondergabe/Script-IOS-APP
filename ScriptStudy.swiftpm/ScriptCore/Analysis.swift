import Foundation

extension ScriptCore {

    // MARK: scenes

    /// Index into `scenes` of the scene containing `line`, or -1 before the first heading. (`sceneIndexFor`)
    public static func sceneIndex(for line: Int, in scenes: [SceneHeading]) -> Int {
        var lo = 0, hi = scenes.count - 1, answer = -1
        while lo <= hi {
            let mid = (lo + hi) / 2
            if scenes[mid].line <= line { answer = mid; lo = mid + 1 } else { hi = mid - 1 }
        }
        return answer
    }

    /// Plain text of a line range for prompts: page markers, collapsed blank lines, no indentation. (`compact`)
    public static func compact(_ lines: [ScriptLine], from: Int, to: Int, sceneNumbers: [Int: Int]? = nil) -> String {
        var out: [String] = []
        var blank = false
        var i = max(0, from)
        while i < min(to, lines.count) {
            defer { i += 1 }
            let l = lines[i]
            if l.kind == .page { out.append("[p. \(l.page)]"); blank = false; continue }
            if l.kind == .pageNumber { continue }
            let t = l.text.trimmed
            if t.isEmpty {
                if !blank && !out.isEmpty { out.append("") }
                blank = true
                continue
            }
            blank = false
            if l.kind == .scene, let n = sceneNumbers?[i] { out.append("[Sc \(n)] \(t)") } else { out.append(t) }
        }
        return out.joined(separator: "\n").trimmed
    }

    // MARK: characters

    private static let parenthetical = Rx(#"\(.*?\)"#)
    private static let contd = Rx(#"\bCONT['’]?D\b"#)
    private static let trailingPunctuation = Rx(#"[\s\-–—.]+$"#)
    private static let asciiUpper = Rx("[A-Z]")

    /// The speaker's name if this line is a character cue, without (V.O.), (CONT'D) and the like. (`cueName`)
    public static func cueName(_ t: String) -> String? {
        let ind = t.indent, u = t.trimmed
        if ind < 14 || ind > 40 || u.count < 2 || u.count > 40 || u.hasSuffix(":") || u.hasPrefix("(")
            || !asciiUpper.test(u) || u != u.uppercased() { return nil }
        var name = parenthetical.replace(u, " ")
        name = contd.replace(name, " ")
        name = trailingPunctuation.replace(name, "")
        name = name.collapsedSpaces.trimmed
        return name.count >= 2 ? name : nil
    }

    /// Every speaking part, in order of first appearance. (`characters`)
    public static func characters(_ lines: [ScriptLine], scenes: [SceneHeading]) -> [CastMember] {
        var cast: [CastMember] = []
        var position: [String: Int] = [:]
        for i in lines.indices {
            let l = lines[i]
            guard l.kind == .text, let name = cueName(l.text) else { continue }
            var j = i + 1
            while j < lines.count && [.blank, .page, .pageNumber].contains(lines[j].kind) {
                if lines[j].kind == .blank { break }
                j += 1
            }
            var parts: [String] = []
            while j < lines.count {
                let m = lines[j]
                if m.kind == .page || m.kind == .pageNumber { j += 1; continue }
                if m.kind != .text { break }
                let ind = m.text.indent
                if ind < 4 || (ind >= 14 && !(ind < 22 && m.text.trimmed.hasPrefix("("))) { break }
                parts.append(m.text.trimmed)
                j += 1
            }
            if parts.isEmpty { continue }
            let text = parts.joined(separator: " ").collapsedSpaces
            let index: Int
            if let found = position[name] { index = found } else {
                index = cast.count
                position[name] = index
                cast.append(CastMember(name: name, speeches: [], scenes: [], words: 0))
            }
            cast[index].speeches.append(Speech(line: i, text: text))
            cast[index].words += text.split(whereSeparator: \.isWhitespace).count
            let s = sceneIndex(for: i, in: scenes)
            if s >= 0 { cast[index].scenes.insert(s) }
        }
        return cast
    }

    // MARK: search

    /// Lines containing `query`, ignoring case and spacing. (`search`)
    public static func search(_ lines: [ScriptLine], _ query: String, limit: Int = 300) -> [SearchHit] {
        let q = query.lowercased().collapsedSpaces.trimmed
        if q.isEmpty { return [] }
        var hits: [SearchHit] = []
        for i in lines.indices where hits.count < limit {
            let l = lines[i]
            if l.kind == .page || l.kind == .pageNumber || l.kind == .blank { continue }
            let t = l.text.collapsedSpaces.trimmed
            if t.lowercased().contains(q) { hits.append(SearchHit(line: i, text: t)) }
        }
        return hits
    }

    // MARK: table read

    private static let intExt = Rx(#"^INT\.?\s*/\s*EXT\.?"#, ignoreCase: true)
    private static let interior = Rx(#"^INT\.?\s+"#, ignoreCase: true)
    private static let exterior = Rx(#"^EXT\.?\s+"#, ignoreCase: true)
    private static let headingParts = Rx(#"\s+[-–—]{1,2}\s+|\s*--\s*"#)
    private static let trailingDot = Rx(#"\.$"#)
    private static let closesParen = Rx(#"\)\s*$"#)
    private static let anyParen = Rx(#"\([^)]*\)"#)

    /// A heading as a narrator would say it: "INT. KITCHEN -- NIGHT" → "Interior. Kitchen. Night." (`speakHeading`)
    static func speakHeading(_ t: String) -> String {
        var u = intExt.replace(t.trimmed, "Interior, exterior.")
        u = interior.replace(u, "Interior. ")
        u = exterior.replace(u, "Exterior. ")
        u = headingParts.split(u).map { trailingDot.replace($0.trimmed, "") }.filter { !$0.isEmpty }.joined(separator: ". ")
        let lowercaseAZ: ClosedRange<Character> = "a"..."z"
        var out = ""
        var previous: Character? = nil
        for c in u.lowercased() {
            let startsWord = previous == nil || " \t\n.,'’-".contains(previous!)
            out.append(startsWord && lowercaseAZ.contains(c) ? Character(c.uppercased()) : c)
            previous = c
        }
        return out.hasSuffix(".") ? out : out + "."
    }

    /// The range as spoken parts: headings and action for a narrator, speeches for each character.
    /// Parentheticals and transitions are not read. (`tableRead`)
    public static func tableRead(_ lines: [ScriptLine], from: Int, to: Int) -> [ReadPart] {
        let end = min(to, lines.count)
        var out: [ReadPart] = []
        var i = max(0, from)
        func skip(_ k: ScriptLine.Kind) -> Bool { k == .page || k == .pageNumber }
        while i < end {
            let l = lines[i]
            if l.kind == .scene { out.append(ReadPart(who: ReadPart.heading, text: speakHeading(l.text), line: i)); i += 1; continue }
            if l.kind != .text || l.text.trimmed.isEmpty { i += 1; continue }
            if let name = cueName(l.text) {
                var parts: [String] = []
                var j = i + 1
                var inParen = false
                while j < end {
                    let m = lines[j]
                    if skip(m.kind) { j += 1; continue }
                    if m.kind != .text { break }
                    let ind = m.text.indent, t = m.text.trimmed
                    if ind < 4 || (ind >= 14 && !(inParen || (ind < 22 && t.hasPrefix("(")))) { break }
                    if inParen || t.hasPrefix("(") { inParen = !closesParen.test(t); j += 1; continue }
                    let spoken = anyParen.replace(t, " ").trimmed
                    if !spoken.isEmpty { parts.append(spoken) }
                    j += 1
                }
                if !parts.isEmpty { out.append(ReadPart(who: name, text: parts.joined(separator: " ").collapsedSpaces, line: i)) }
                i = j
                continue
            }
            let u = l.text.trimmed
            if l.text.indent >= 14 || (u.hasSuffix(":") && u == u.uppercased()) { i += 1; continue }  // transitions, centred text
            var parts: [String] = []
            var j = i
            while j < end {
                let m = lines[j]
                if skip(m.kind) { j += 1; continue }
                if m.kind != .text || m.text.trimmed.isEmpty || m.text.indent >= 4 { break }
                parts.append(m.text.trimmed)
                j += 1
            }
            if !parts.isEmpty { out.append(ReadPart(who: ReadPart.action, text: parts.joined(separator: " ").collapsedSpaces, line: i)) }
            i = max(j, i + 1)
        }
        return out
    }
}
