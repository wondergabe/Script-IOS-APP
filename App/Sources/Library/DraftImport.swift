import Foundation
import ScriptCore

/// Turns a file's bytes into a laid-out script.
enum DraftImport {
    enum Failure: Error, Equatable, LocalizedError {
        case empty
        case pdfNotYetSupported
        case notText

        var errorDescription: String? {
            switch self {
            case .empty: "That file is empty."
            case .pdfNotYetSupported: "PDF scripts come in the next update. For now, open a Fountain (.fountain), Final Draft (.fdx) or plain-text script."
            case .notText: "That file isn't a script the app can read. Open a Fountain (.fountain), Final Draft (.fdx) or plain-text script."
            }
        }
    }

    static func document(from data: Data, fileName: String) throws -> ScriptDocument {
        if data.isEmpty { throw Failure.empty }
        if data.starts(with: Array("%PDF".utf8)) { throw Failure.pdfNotYetSupported }
        guard var text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else { throw Failure.notText }
        if text.hasPrefix("\u{FEFF}") { text.removeFirst() }
        return ScriptCore.fromText(text, name: fileName)
    }
}
