import ScriptCore
import XCTest
@testable import ScriptStudy

final class NoteStoreTests: XCTestCase {
    var folder: URL!
    var store: NoteStore!
    let doc = ScriptCore.fromText("EXT. PORCH - DAY\n\nMarco sits.\n\nMARCO\nIs it ready?\n", name: "porch.fountain")

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("notes-\(UUID().uuidString)", isDirectory: true)
        store = NoteStore(folder: folder)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func line(_ text: String) -> Int { doc.lines.firstIndex { $0.text.trimmingCharacters(in: .whitespaces) == text }! }

    func testNoteOnALineQuotesItWithoutIndentation() throws {
        let note = try XCTUnwrap(ScriptNote(on: line("Is it ready?"), in: doc, script: "abc", color: .yellow))
        XCTAssertEqual(note.quote, "Is it ready?")
        XCTAssertEqual(note.start, .init(line: line("Is it ready?"), offset: doc.lines[line("Is it ready?")].text.prefix { $0 == " " }.count))
        XCTAssertEqual(note.end.offset, doc.lines[line("Is it ready?")].text.count)
        XCTAssertEqual(note.page, 1)
        XCTAssertTrue(note.id.hasPrefix("a-abc-"))
    }

    func testBlankLinesAndPageMarkersTakeNoNote() {
        XCTAssertNil(ScriptNote(on: doc.lines.firstIndex { $0.kind == .blank }!, in: doc, script: "abc", color: .yellow))
        XCTAssertNil(ScriptNote(on: doc.lines.firstIndex { $0.kind == .page }!, in: doc, script: "abc", color: .yellow))
        XCTAssertNil(ScriptNote(on: 999, in: doc, script: "abc", color: .yellow))
    }

    func testNothingSavedLoadsEmpty() {
        XCTAssertEqual(store.load(script: "abc"), [])
    }

    func testSaveThenLoad() throws {
        var note = try XCTUnwrap(ScriptNote(on: line("Marco sits."), in: doc, script: "abc", color: .pink))
        note.text = "He's waiting for her."
        try store.save([note], script: "abc")
        XCTAssertEqual(NoteStore(folder: folder).load(script: "abc"), [note])
        XCTAssertEqual(store.load(script: "other"), [])
    }

    /// The web app's annotation fields, so notes can move between the two apps later.
    func testFileUsesTheWebAppsFieldNames() throws {
        let note = try XCTUnwrap(ScriptNote(on: line("Marco sits."), in: doc, script: "abc", color: .green))
        try store.save([note], script: "abc")
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: store.fileURL(script: "abc"))) as? [String: Any])
        let saved = try XCTUnwrap((json["notes"] as? [[String: Any]])?.first)
        XCTAssertEqual(Set(saved.keys), ["type", "script", "id", "s", "e", "color", "quote", "note", "page", "created", "tags"])
        XCTAssertEqual(saved["type"] as? String, "ann")
        XCTAssertEqual(saved["color"] as? String, "green")
        XCTAssertEqual((saved["s"] as? [String: Int])?["l"], line("Marco sits."))
    }

    func testUnreadableFileIsSetAsideNotOverwritten() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("not notes".utf8).write(to: store.fileURL(script: "abc"))
        XCTAssertEqual(store.load(script: "abc"), [])
        try store.save([], script: "abc")
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        XCTAssertEqual(names.filter { $0.contains("unreadable") }.count, 1)
    }

    func testNotesSortInScriptOrder() throws {
        let later = try XCTUnwrap(ScriptNote(on: line("Is it ready?"), in: doc, script: "abc", color: .yellow))
        let earlier = try XCTUnwrap(ScriptNote(on: line("Marco sits."), in: doc, script: "abc", color: .yellow))
        XCTAssertEqual([later, earlier].sorted().map(\.quote), ["Marco sits.", "Is it ready?"])
    }
}
