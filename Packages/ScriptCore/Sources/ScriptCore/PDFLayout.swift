import Foundation

/// A run of text on a PDF page, as a PDF reader reports it. `x` and `y` are in page points with y growing upward
/// (PDF space), so higher `y` is nearer the top of the page.
public struct TextItem: Equatable, Sendable {
    public var text: String
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double
    public init(text: String, x: Double, y: Double, width: Double, height: Double) {
        self.text = text; self.x = x; self.y = y; self.width = width; self.height = height
    }
}

extension ScriptCore {

    private static let pageNumberLine = Rx(#"^\s*\d{1,3}\.?\s*$"#)
    private static let trailingSpace = Rx(#"\s+$"#)
    private static let endsInSpace = Rx(#"\s$"#)
    private static let startsWithSpace = Rx(#"^\s"#)

    /// JavaScript's `Math.round`: halves round up, toward positive infinity.
    private static func jsRound(_ v: Double) -> Int { Int((v + 0.5).rounded(.down)) }

    private static func median(_ a: [Double]) -> Double {
        guard !a.isEmpty else { return 0 }
        return a.sorted()[a.count / 2]
    }

    private struct Row { var y: Double; var items: [TextItem] }

    /// Positioned text from a PDF's pages turned into script lines, with indentation rebuilt from the x positions,
    /// blank lines from the vertical gaps, and page numbers and scene headings recognised. (`build`)
    public static func build(_ pages: [[TextItem]]) -> ScriptDocument {
        let all = pages.flatMap { $0 }.filter { !$0.text.trimmed.isEmpty }
        let cw = { (m: Double) in m == 0 ? 7.2 : m }(median(all.filter { $0.text.count >= 4 && $0.width > 0 }.map { $0.width / Double($0.text.count) }))

        // Group into rows per page: top of the page first, then left to right.
        let rowsPerPage: [[Row]] = pages.map { items in
            let its = items.enumerated().filter { !$0.element.text.isEmpty }.sorted {
                if $0.element.y != $1.element.y { return $0.element.y > $1.element.y }
                if $0.element.x != $1.element.x { return $0.element.x < $1.element.x }
                return $0.offset < $1.offset  // JavaScript's sort is stable
            }.map(\.element)
            var rows: [Row] = []
            for it in its {
                if let r = rows.last, abs(r.y - it.y) <= 2 { rows[rows.count - 1].items.append(it) } else { rows.append(Row(y: it.y, items: [it])) }
            }
            for i in rows.indices {
                rows[i].items = rows[i].items.enumerated().sorted { $0.element.x != $1.element.x ? $0.element.x < $1.element.x : $0.offset < $1.offset }.map(\.element)
            }
            return rows.filter { $0.items.contains { !$0.text.trimmed.isEmpty } }
        }

        // Left margin: the leftmost row-start x that recurs often (action lines), ignoring stray marks.
        var counts: [Int: Int] = [:]
        var nRows = 0
        for r in rowsPerPage.flatMap({ $0 }) {
            nRows += 1
            let k = jsRound(r.items.first { !$0.text.trimmed.isEmpty }!.x)
            counts[k, default: 0] += 1
        }
        let minCount = max(3, jsRound(Double(nRows) * 0.03))
        let left = counts.filter { $0.value >= minCount }.keys.min() ?? counts.keys.min() ?? 0

        var lines: [ScriptLine] = []
        var scenes: [SceneHeading] = []
        var maxCols = 0
        for (pi, rows) in rowsPerPage.enumerated() {
            let page = pi + 1
            lines.append(ScriptLine(.page, "", page: page))
            var gaps: [Double] = []
            for i in rows.indices.dropFirst() { gaps.append(rows[i - 1].y - rows[i].y) }
            let lh = { (m: Double) in m == 0 ? 12 : m }(median(gaps.filter { $0 > 4 }))
            for (ri, r) in rows.enumerated() {
                if ri > 0 {
                    let blanks = max(0, min(2, jsRound((rows[ri - 1].y - r.y) / lh) - 1))
                    for _ in 0..<blanks { lines.append(ScriptLine(.blank, "", page: page)) }
                }
                var s = ""
                var prevEnd: Double? = nil
                for it in r.items {
                    let col = max(0, jsRound((it.x - Double(left)) / cw))
                    if col > s.count { s += String(repeating: " ", count: col - s.count) }
                    else if !s.isEmpty && !endsInSpace.test(s) && !startsWithSpace.test(it.text),
                            let end = prevEnd, it.x - end > cw * 0.4 { s += " " }
                    s += it.text
                    prevEnd = it.x + it.width
                }
                s = trailingSpace.replace(s, "")
                let first = ri == 0, last = ri == rows.count - 1
                var kind = ScriptLine.Kind.text
                if pageNumberLine.test(s) && (first || last) { kind = .pageNumber }
                else if Rx.sceneHeading.test(s) { kind = .scene }
                if kind != .pageNumber { maxCols = max(maxCols, s.count) }
                lines.append(ScriptLine(kind, s, page: page))
                if kind == .scene { scenes.append(SceneHeading(number: scenes.count + 1, line: lines.count - 1, title: s.trimmed, page: page)) }
            }
        }
        // A scene 0 for anything before the first heading (cold opens).
        if let firstScene = scenes.first, let firstText = lines.firstIndex(where: { $0.kind == .text && $0.page > 1 }), firstText < firstScene.line {
            scenes.insert(SceneHeading(number: 0, line: firstText, title: "OPENING", page: lines[firstText].page), at: 0)
        }
        return ScriptDocument(lines: lines, scenes: scenes, maxColumns: min(maxCols, 90))
    }
}
