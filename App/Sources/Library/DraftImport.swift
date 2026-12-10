import Foundation
import ScriptCore

/// Turns a file's bytes into a laid-out script.
enum DraftImport {
    enum Failure: Error, Equatable, LocalizedError {
        case empty
        case pdfUnreadable
        case pdfHasNoText
        case notText

        var errorDescription: String? {
            switch self {
            case .empty: "That file is empty."
            case .pdfUnreadable: "That PDF couldn't be opened. It may be damaged or password-protected."
            case .pdfHasNoText: "That PDF has no text to read, which usually means it's a scan or a photo of the pages. Open a PDF exported from a screenwriting app, or a Fountain (.fountain), Final Draft (.fdx) or plain-text script."
            case .notText: "That file isn't a script the app can read. Open a PDF, Fountain (.fountain), Final Draft (.fdx) or plain-text script."
            }
        }
    }

    static func document(from data: Data, fileName: String) throws -> ScriptDocument {
        if data.isEmpty { throw Failure.empty }
        if data.starts(with: Array("%PDF".utf8)) { return try pdfDocument(from: data, fileName: fileName) }
        guard var text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else { throw Failure.notText }
        if text.hasPrefix("\u{FEFF}") { text.removeFirst() }
        return ScriptCore.fromText(text, name: fileName)
    }

    /// Reads a PDF's positioned text and lays it out the way the web app does. Slow for long scripts: call it off the main thread.
    static func pdfDocument(from data: Data, fileName: String) throws -> ScriptDocument {
        guard let pages = PDFText.pages(from: data), !pages.isEmpty else { throw Failure.pdfUnreadable }
        guard pages.contains(where: { $0.contains { !$0.text.trimmingCharacters(in: .whitespaces).isEmpty } }) else { throw Failure.pdfHasNoText }
        var document = ScriptCore.build(pages)
        let name = (fileName as NSString).deletingPathExtension
        document.title = name.isEmpty ? "Script" : name
        return document
    }
}
