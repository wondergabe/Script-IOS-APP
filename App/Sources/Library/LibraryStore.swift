import CryptoKit
import Foundation

/// The writer's scripts, kept between launches: a copy of each file's own bytes, plus the page they were last on.
///
/// Files live in Application Support/Library: `library.json` lists the scripts, most recently opened first, and each
/// script's bytes sit beside it named by a hash of those bytes, so the same file opened twice is one entry. Dates are
/// kept in the index itself rather than read from file attributes, which are a "required reason" API. An index that
/// can't be read is renamed aside rather than overwritten, as `InkStore` does.
struct LibraryStore {
    let folder: URL

    static var standard: LibraryStore {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return LibraryStore(folder: support.appendingPathComponent("Library", isDirectory: true))
    }

    struct Entry: Codable, Equatable, Identifiable, Hashable {
        var id: String
        var fileName: String
        /// Milliseconds since 1970.
        var added: Double
        var opened: Double
        var lastPage: Int
    }

    private var index: URL { folder.appendingPathComponent("library.json") }

    private func copyURL(_ id: String) -> URL { folder.appendingPathComponent("\(id).script") }

    /// Most recently opened first. Empty when nothing is saved, or when the index is unreadable (it's then set aside).
    func load() -> [Entry] {
        guard let data = try? Data(contentsOf: index) else { return [] }
        do {
            return try JSONDecoder().decode(File.self, from: data).scripts
        } catch {
            let stamp = Int(Date().timeIntervalSince1970)
            try? FileManager.default.moveItem(at: index, to: folder.appendingPathComponent("library.unreadable-\(stamp).json"))
            return []
        }
    }

    func data(for entry: Entry) throws -> Data {
        try Data(contentsOf: copyURL(entry.id))
    }

    /// Keeps a copy of the file and puts it at the top. Adding the same bytes again keeps the page the writer was on.
    @discardableResult
    func add(fileName: String, data: Data) throws -> Entry {
        let id = SHA256.hash(data: data).prefix(16).map { String(format: "%02x", $0) }.joined()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try data.write(to: copyURL(id), options: [.atomic, .completeFileProtection])
        var scripts = load()
        let now = Self.now
        var entry = scripts.first { $0.id == id } ?? Entry(id: id, fileName: fileName, added: now, opened: now, lastPage: 1)
        entry.fileName = fileName
        entry.opened = now
        scripts.removeAll { $0.id == id }
        scripts.insert(entry, at: 0)
        try save(scripts)
        return entry
    }

    func markOpened(_ id: String) throws {
        try update(id) { $0.opened = Self.now }
    }

    func setLastPage(_ page: Int, for id: String) throws {
        try update(id, reorder: false) { $0.lastPage = max(1, page) }
    }

    /// Takes the app's copy away. The original file in Files, and the script's ink and notes, are left alone.
    func remove(_ id: String) throws {
        try save(load().filter { $0.id != id })
        try? FileManager.default.removeItem(at: copyURL(id))
    }

    /// How far through the script the writer is, from 0 to 1.
    static func progress(lastPage: Int, pageCount: Int) -> Double {
        guard pageCount > 0 else { return 0 }
        return min(1, max(0, Double(lastPage) / Double(pageCount)))
    }

    private func update(_ id: String, reorder: Bool = true, _ change: (inout Entry) -> Void) throws {
        var scripts = load()
        guard let i = scripts.firstIndex(where: { $0.id == id }) else { return }
        change(&scripts[i])
        if reorder { scripts.insert(scripts.remove(at: i), at: 0) }
        try save(scripts)
    }

    private func save(_ scripts: [Entry]) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try JSONEncoder().encode(File(version: 1, scripts: scripts)).write(to: index, options: [.atomic, .completeFileProtection])
    }

    private static var now: Double { (Date().timeIntervalSince1970 * 1000).rounded() }

    private struct File: Codable {
        var version: Int
        var scripts: [Entry]
    }
}
