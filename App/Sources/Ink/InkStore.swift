import CryptoKit
import Foundation
import PencilKit
import ScriptCore

/// Keeps each script's Pencil ink on disk, one file per script, so it survives closing the reader and the app.
///
/// Files live in Application Support/Ink and are named by `key(for:)`, a hash of the script's text: the same
/// script reopened (even renamed) finds its ink again. A file that can't be read is renamed aside rather than
/// overwritten, so ink is never silently lost.
struct InkStore {
    let folder: URL

    static var standard: InkStore {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return InkStore(folder: support.appendingPathComponent("Ink", isDirectory: true))
    }

    /// The script's identity for its ink: the first 16 bytes of SHA-256 over its laid-out text, in hex.
    static func key(for document: ScriptDocument) -> String {
        let text = document.lines.map(\.text).joined(separator: "\n")
        return SHA256.hash(data: Data(text.utf8)).prefix(16).map { String(format: "%02x", $0) }.joined()
    }

    func fileURL(script: String) -> URL {
        folder.appendingPathComponent("\(script).ink")
    }

    /// Ink by page number. Empty when nothing is saved, or when the file is unreadable (it's then set aside).
    func load(script: String) -> [Int: PKDrawing] {
        let url = fileURL(script: script)
        guard let data = try? Data(contentsOf: url) else { return [:] }
        do {
            let file = try JSONDecoder().decode(File.self, from: data)
            var ink: [Int: PKDrawing] = [:]
            for (page, bytes) in file.pages {
                guard let number = Int(page) else { continue }
                ink[number] = try PKDrawing(data: bytes)
            }
            return ink
        } catch {
            setAside(url)
            return [:]
        }
    }

    func save(_ ink: [Int: PKDrawing], script: String) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var pages: [String: Data] = [:]
        for (page, drawing) in ink where !drawing.strokes.isEmpty {
            pages[String(page)] = drawing.dataRepresentation()
        }
        let data = try JSONEncoder().encode(File(version: 1, pages: pages))
        try data.write(to: fileURL(script: script), options: [.atomic, .completeFileProtection])
    }

    private func setAside(_ url: URL) {
        let stamp = Int(Date().timeIntervalSince1970)
        let aside = url.deletingPathExtension().appendingPathExtension("unreadable-\(stamp).ink")
        try? FileManager.default.moveItem(at: url, to: aside)
    }

    private struct File: Codable {
        var version: Int
        var pages: [String: Data]
    }
}
