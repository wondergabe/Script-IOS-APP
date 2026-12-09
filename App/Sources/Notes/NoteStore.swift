import Foundation
import ScriptCore

/// A highlight with an optional note, anchored to text in the script. Its fields and their JSON names are the web
/// app's annotation (`type: 'ann'`), so notes can move between the two apps later.
struct ScriptNote: Codable, Equatable, Identifiable, Comparable {
    struct Point: Codable, Equatable {
        var line: Int
        var offset: Int
        enum CodingKeys: String, CodingKey { case line = "l", offset = "o" }
    }

    enum Color: String, Codable, CaseIterable, Identifiable {
        case yellow, green, pink, blue
        var id: String { rawValue }
        var label: String { rawValue.capitalized }
    }

    var type = "ann"
    var script: String
    var id: String
    var start: Point
    var end: Point
    var color: Color
    var quote: String
    var text: String
    var page: Int
    /// Milliseconds since 1970, as JavaScript's `Date.now()`.
    var created: Double

    enum CodingKeys: String, CodingKey {
        case type, script, id, start = "s", end = "e", color, quote, text = "note", page, created
    }

    /// A note covering one line of the script, from its first to its last character. Nil for blank lines, page
    /// markers and page numbers, which have nothing to quote.
    init?(on line: Int, in document: ScriptDocument, script: String, color: Color) {
        guard document.lines.indices.contains(line) else { return nil }
        let l = document.lines[line]
        guard l.kind == .text || l.kind == .scene else { return nil }
        let quote = l.text.trimmingCharacters(in: .whitespaces)
        guard !quote.isEmpty else { return nil }
        self.script = script
        self.id = "a-\(script.prefix(10))-\(UUID().uuidString.prefix(8).lowercased())"
        self.start = Point(line: line, offset: l.text.prefix { $0 == " " }.count)
        self.end = Point(line: line, offset: l.text.count)
        self.color = color
        self.quote = String(quote.prefix(1200))
        self.text = ""
        self.page = l.page
        self.created = (Date().timeIntervalSince1970 * 1000).rounded()
    }

    static func < (a: Self, b: Self) -> Bool {
        (a.start.line, a.start.offset, a.created) < (b.start.line, b.start.offset, b.created)
    }
}

/// Keeps each script's notes on disk, one file per script in Application Support/Notes, keyed like the ink
/// (`InkStore.key(for:)`). A file that can't be read is renamed aside rather than overwritten.
struct NoteStore {
    let folder: URL

    static var standard: NoteStore {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return NoteStore(folder: support.appendingPathComponent("Notes", isDirectory: true))
    }

    func fileURL(script: String) -> URL {
        folder.appendingPathComponent("\(script).notes.json")
    }

    func load(script: String) -> [ScriptNote] {
        let url = fileURL(script: script)
        guard let data = try? Data(contentsOf: url) else { return [] }
        do {
            return try JSONDecoder().decode(File.self, from: data).notes.sorted()
        } catch {
            let aside = folder.appendingPathComponent("\(script).unreadable-\(Int(Date().timeIntervalSince1970)).notes.json")
            try? FileManager.default.moveItem(at: url, to: aside)
            return []
        }
    }

    func save(_ notes: [ScriptNote], script: String) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(File(version: 1, notes: notes.sorted()))
        try data.write(to: fileURL(script: script), options: [.atomic, .completeFileProtection])
    }

    private struct File: Codable {
        var version: Int
        var notes: [ScriptNote]
    }
}
