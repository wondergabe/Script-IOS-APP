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
    /// Technique tags, like "Subtext" or "Setup", as the web app's annotations carry them.
    var tags: [String] = []

    enum CodingKeys: String, CodingKey {
        case type, script, id, start = "s", end = "e", color, quote, text = "note", page, created, tags
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        type = try c.decodeIfPresent(String.self, forKey: .type) ?? "ann"
        script = try c.decode(String.self, forKey: .script)
        id = try c.decode(String.self, forKey: .id)
        start = try c.decode(Point.self, forKey: .start)
        end = try c.decode(Point.self, forKey: .end)
        color = try c.decode(Color.self, forKey: .color)
        quote = try c.decode(String.self, forKey: .quote)
        text = try c.decodeIfPresent(String.self, forKey: .text) ?? ""
        page = try c.decode(Int.self, forKey: .page)
        created = try c.decode(Double.self, forKey: .created)
        tags = try c.decodeIfPresent([String].self, forKey: .tags) ?? []
    }

    /// A highlight from one point in the script to another, quoting the words between, without indentation.
    init?(from start: Point, to end: Point, in document: ScriptDocument, script: String, color: Color) {
        guard document.lines.indices.contains(start.line), document.lines.indices.contains(end.line),
              (start.line, start.offset) < (end.line, end.offset) else { return nil }
        self.script = script
        self.id = "a-\(script.prefix(10))-\(UUID().uuidString.prefix(8).lowercased())"
        self.start = start
        self.end = end
        self.color = color
        self.text = ""
        self.page = document.lines[start.line].page
        self.created = (Date().timeIntervalSince1970 * 1000).rounded()
        var parts: [String] = []
        for l in start.line...end.line {
            let line = document.lines[l]
            guard line.kind == .text || line.kind == .scene else { continue }
            let chars = Array(line.text)
            let indent = line.text.prefix { $0 == " " }.count
            let from = l == start.line ? start.offset : indent
            let to = l == end.line ? min(end.offset, chars.count) : chars.count
            if from < to { parts.append(String(chars[from..<to]).trimmingCharacters(in: .whitespaces)) }
        }
        let quote = parts.filter { !$0.isEmpty }.joined(separator: "\n")
        guard !quote.isEmpty else { return nil }
        self.quote = String(quote.prefix(1200))
    }

    func covers(line: Int) -> Bool { (start.line...end.line).contains(line) }

    /// The characters of `line` this note highlights, skipping indentation; nil when it doesn't reach the line.
    func span(onLine line: Int, text: String) -> Range<Int>? {
        guard covers(line: line) else { return nil }
        let indent = text.prefix { $0 == " " }.count
        let from = line == start.line ? start.offset : indent
        let to = line == end.line ? min(end.offset, text.count) : text.count
        return from < to ? from..<to : nil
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
