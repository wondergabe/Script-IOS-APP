import Foundation
import ScriptCore

enum DraftImport {
    enum Failure: Error, Equatable, LocalizedError {
        case empty
        case pdfNotYetSupported
        case notText
        var errorDescription: String? { nil }  // stub
    }

    static func document(from data: Data, fileName: String) throws -> ScriptDocument {
        ScriptDocument(lines: [], scenes: [], maxColumns: 0)  // stub
    }
}
