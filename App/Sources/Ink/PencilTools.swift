import CoreGraphics
import Foundation

/// The eraser over a highlight removes it. A note with the writer's own words is never erased this way: it is
/// deleted only on purpose, from the note itself.
enum HighlightErase {
    /// The ids of highlights under the eraser at `point` (page points).
    static func erased(at point: CGPoint, on page: ScriptPage, notes: [ScriptNote]) -> [String] {
        let row = Int(((point.y - ScriptPage.margin.y) / ScriptPage.lineHeight).rounded(.down))
        guard page.lineIndices.indices.contains(row) else { return [] }
        let line = page.lineIndices[row]
        let column = (point.x - ScriptPage.margin.x) / HighlightSnap.characterWidth
        let text = page.lines[row].text
        return notes.filter { note in
            guard note.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  let span = note.span(onLine: line, text: text) else { return false }
            // A character of slack each side, as an eraser is wider than a pen.
            return column >= CGFloat(span.lowerBound) - 1 && column <= CGFloat(span.upperBound) + 1
        }.map(\.id)
    }
}

/// What to tell the writer when a circle can't become an X-ray, so a circle never just vanishes.
enum XRayFeedback {
    static func problem(circledLines: [Int], scene: SceneXRay.Scene?, busyWith: String?) -> String? {
        if let busyWith { return "Claude is still reading \(busyWith). Circle again when it's done." }
        if circledLines.isEmpty || scene == nil { return "Circle some lines of a scene, and Claude will read that scene." }
        return nil
    }
}

/// Every tool, one Pencil tap away: the rail beside the page and the palette a squeeze opens at the Pencil.
enum PencilPalette {
    static let tools: [InkTool] = [.pen, .highlighter, .eraser, .xray]
    static let colours: [PenColor] = PenColor.allCases
    static let size = CGSize(width: 300, height: 132)

    /// Where to centre the palette: at the Pencil when it's hovering, kept fully on screen; else mid-screen.
    static func centre(near pencil: CGPoint?, in screen: CGRect) -> CGPoint {
        guard let pencil else { return CGPoint(x: screen.midX, y: screen.midY) }
        let halfW = size.width / 2, halfH = size.height / 2
        return CGPoint(x: min(max(pencil.x, screen.minX + halfW), screen.maxX - halfW),
                       y: min(max(pencil.y, screen.minY + halfH), screen.maxY - halfH))
    }
}

extension PencilTap {
    /// A Pencil Pro squeeze opens the palette at the Pencil, whatever the double-tap setting.
    static let squeezeOpensPalette = true
}
