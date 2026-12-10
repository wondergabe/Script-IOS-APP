import CoreGraphics
import Foundation
import ScriptCore

/// Turns a rough highlighter swipe into a clean highlight of whole words, the way a careful hand would have drawn it.
enum HighlightSnap {
    static let characterWidth: CGFloat = 7.2  // Courier Prime and Courier at 12 pt

    /// The highlight for a swipe's bounds on a page (page points), or nil when it covers no words.
    static func note(swipe: CGRect, on page: ScriptPage, in document: ScriptDocument, script: String, color: ScriptNote.Color) -> ScriptNote? {
        // Lines the swipe really crosses: at least 40% of the line's height, so a slightly high stroke doesn't catch the line above.
        let rows = page.lineIndices.indices.filter { row in
            let top = ScriptPage.margin.y + CGFloat(row) * ScriptPage.lineHeight
            let overlap = min(swipe.maxY, top + ScriptPage.lineHeight) - max(swipe.minY, top)
            return overlap >= ScriptPage.lineHeight * 0.4
        }.filter { !page.lines[$0].text.trimmingCharacters(in: .whitespaces).isEmpty }
        guard let firstRow = rows.first, let lastRow = rows.last else { return nil }

        let firstText = Array(page.lines[firstRow].text), lastText = Array(page.lines[lastRow].text)
        // A hair of tolerance, so a swipe that ends exactly on a word's edge reaches it despite rounding.
        let column = { (x: CGFloat) in Int(((x - ScriptPage.margin.x) / characterWidth + 0.01).rounded(.down)) }

        // Start: back to the beginning of the word under the pen, or forward past spaces.
        var from = max(0, min(column(swipe.minX), firstText.count - 1))
        if firstText[from] == " " { while from < firstText.count, firstText[from] == " " { from += 1 } }
        else { while from > 0, firstText[from - 1] != " " { from -= 1 } }
        // End: on to the end of the word under the pen, or back past spaces.
        var to = max(0, min(column(swipe.maxX), lastText.count - 1))
        if lastText[to] == " " { while to > 0, lastText[to] == " " { to -= 1 } }
        while to + 1 < lastText.count, lastText[to + 1] != " " { to += 1 }

        return ScriptNote(from: .init(line: page.lineIndices[firstRow], offset: from),
                          to: .init(line: page.lineIndices[lastRow], offset: to + 1),
                          in: document, script: script, color: color)
    }
}

enum NoteTags {
    /// Tags offered with one tap; the writer can add their own.
    static let suggested = ["Subtext", "Setup", "Payoff", "Character", "Conflict", "Dialogue", "Structure", "Steal this"]

    /// Adds a tag in title case, ignoring blanks and duplicates of any case.
    static func adding(_ tag: String, to tags: [String]) -> [String] {
        let clean = tag.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return tags }
        let titled = clean.prefix(1).uppercased() + clean.dropFirst()
        if tags.contains(where: { $0.caseInsensitiveCompare(titled) == .orderedSame }) { return tags }
        return tags + [titled]
    }
}

/// What the writer has done in each scene, for the scene list.
enum SceneSummary {
    struct Row: Identifiable, Equatable {
        var scene: SceneHeading
        var index: Int
        var pages: Int
        /// Pencil strokes (ink) beside the scene's lines.
        var marks: Int
        /// Notes with the writer's own words.
        var notes: Int
        /// Highlights with no words.
        var highlights: Int
        var xrays: Int
        var id: Int { index }
    }

    static func rows(for document: ScriptDocument, notes: [ScriptNote], inkBounds: [Int: [CGRect]]) -> [Row] {
        let scenes = document.scenes
        var rows = scenes.enumerated().map { i, scene -> Row in
            let end = i + 1 < scenes.count ? scenes[i + 1].line : document.lines.count
            let pages = Set(document.lines[scene.line..<end].map(\.page)).count
            return Row(scene: scene, index: i, pages: pages, marks: 0, notes: 0, highlights: 0, xrays: 0)
        }
        func sceneOf(_ line: Int) -> Int? {
            let i = ScriptCore.sceneIndex(for: line, in: scenes)
            return i >= 0 ? i : nil
        }
        for note in notes {
            guard let i = sceneOf(note.start.line) else { continue }
            let own = note.text.components(separatedBy: SceneXRay.marker).first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if note.text.contains(SceneXRay.marker) { rows[i].xrays += 1 }
            if !own.isEmpty { rows[i].notes += 1 }
            if note.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { rows[i].highlights += 1 }
        }
        let pages = Dictionary(ScriptPage.split(document.lines).map { ($0.number, $0) }, uniquingKeysWith: { a, _ in a })
        for (number, bounds) in inkBounds {
            guard let page = pages[number], !page.lineIndices.isEmpty else { continue }
            for rect in bounds {
                let row = Int(((rect.midY - ScriptPage.margin.y) / ScriptPage.lineHeight).rounded(.down))
                let line = page.lineIndices[max(0, min(row, page.lineIndices.count - 1))]
                if let i = sceneOf(line) { rows[i].marks += 1 }
            }
        }
        return rows
    }
}

enum ReaderZoom {
    static let range: ClosedRange<CGFloat> = 1...4
    static func clamped(_ zoom: CGFloat) -> CGFloat { min(range.upperBound, max(range.lowerBound, zoom)) }
}
