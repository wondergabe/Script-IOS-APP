import Foundation
import PDFKit
import ScriptCore

/// Reads a PDF's text with its positions, one word per item, the shape `ScriptCore.build` expects
/// (the web app gets the same from pdf.js).
enum PDFText {
    /// Text items for each page, top-level coordinates in PDF space (y grows upward). Nil when the data isn't a PDF.
    static func pages(from data: Data) -> [[TextItem]]? {
        guard let pdf = PDFDocument(data: data) else { return nil }
        return (0..<pdf.pageCount).map { index in
            guard let page = pdf.page(at: index) else { return [] }
            return items(on: page)
        }
    }

    private static let word = try! NSRegularExpression(pattern: #"\S+"#)

    /// One item per word. Positions come from a text selection of the word's range: PDFKit's per-character
    /// bounds don't line up with `page.string` past the first line break, but selections do.
    private static func items(on page: PDFPage) -> [TextItem] {
        guard let string = page.string, !string.isEmpty else { return [] }
        return word.matches(in: string, range: NSRange(location: 0, length: (string as NSString).length)).compactMap { match in
            guard let selection = page.selection(for: match.range) else { return nil }
            let box = selection.bounds(for: page)
            guard !box.isEmpty, !box.isNull else { return nil }
            return TextItem(text: (string as NSString).substring(with: match.range), x: box.minX, y: box.minY, width: box.width, height: box.height)
        }
    }
}
