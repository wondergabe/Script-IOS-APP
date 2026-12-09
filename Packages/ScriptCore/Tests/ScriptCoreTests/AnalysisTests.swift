import XCTest
@testable import ScriptCore

/// Port of the web app's test/t_chars.js and test/t_tr.js. Same inputs, same expectations.
final class AnalysisTests: XCTestCase {
    let lines = Fixtures.kitchenAndDock
    let scenes = Fixtures.kitchenAndDockScenes

    // MARK: characters

    func testCharactersFindsEachSpeakerOnceAndStripsExtensions() {
        let cast = ScriptCore.characters(lines, scenes: scenes)
        XCTAssertEqual(cast.map(\.name).sorted(), ["NORA", "SAM"], "THE END and CUT TO: are not speakers")
    }

    func testCharactersCollectsSpeechesScenesAndWords() throws {
        let cast = ScriptCore.characters(lines, scenes: scenes)
        let nora = try XCTUnwrap(cast.first { $0.name == "NORA" })
        XCTAssertEqual(nora.speeches.count, 2)
        XCTAssertEqual(nora.scenes, [0])
        XCTAssertEqual(nora.speeches[0], Speech(line: 4, text: "We leave at midnight."))

        let sam = try XCTUnwrap(cast.first { $0.name == "SAM" })
        XCTAssertEqual(sam.speeches.count, 2)
        XCTAssertEqual(sam.scenes, [0, 1])
        XCTAssertEqual(sam.speeches[0].text, "(calling) Not without the keys.", "parentheticals stay in the speech")
        XCTAssertEqual(sam.words, 7)
    }

    func testCharactersAreInFirstAppearanceOrder() {
        XCTAssertEqual(ScriptCore.characters(lines, scenes: scenes).map(\.name), ["NORA", "SAM"])
    }

    func testCharactersOfEmptyScriptIsEmpty() {
        XCTAssertEqual(ScriptCore.characters([], scenes: []), [])
    }

    // MARK: search

    func testSearchIsCaseInsensitiveAndCollapsesSpaces() {
        XCTAssertEqual(ScriptCore.search(lines, "THE KEYS").map(\.line), [9])
        XCTAssertEqual(ScriptCore.search(lines, "nora").map(\.line), [2, 4, 11])
        XCTAssertEqual(ScriptCore.search(lines, "midnight  ").map(\.line), [5], "trailing space is ignored")
    }

    func testSearchReturnsTrimmedText() {
        XCTAssertEqual(ScriptCore.search(lines, "keys").first?.text, "Not without the keys.")
    }

    func testSearchBlankQueryFindsNothing() {
        XCTAssertEqual(ScriptCore.search(lines, " ").count, 0)
        XCTAssertEqual(ScriptCore.search(lines, "").count, 0)
    }

    func testSearchHonoursLimit() {
        XCTAssertEqual(ScriptCore.search(lines, "e", limit: 3).count, 3)
        XCTAssertEqual(ScriptCore.search(lines, "e", limit: 1).count, 1)
    }

    // MARK: table read

    func testTableReadSplitsIntoNarratorAndCharacterParts() {
        let parts = ScriptCore.tableRead(Fixtures.tableRead, from: 0, to: Fixtures.tableRead.count)
        XCTAssertEqual(parts, [
            ReadPart(who: ReadPart.heading, text: "Interior. Kitchen. Night.", line: 0),
            ReadPart(who: ReadPart.action, text: "Nora pours coffee. The radio hums.", line: 2),
            ReadPart(who: "NORA", text: "We leave at midnight.", line: 5),
            ReadPart(who: "SAM", text: "Not without the keys.", line: 8),
            ReadPart(who: "NORA", text: "Then find them.", line: 14),
        ])
    }

    func testTableReadOfEmptyRangeIsEmpty() {
        XCTAssertEqual(ScriptCore.tableRead(Fixtures.tableRead, from: 3, to: 3), [])
    }

    // MARK: scene lookup and prompt text

    func testSceneIndexBoundaries() {
        XCTAssertEqual(ScriptCore.sceneIndex(for: 0, in: scenes), 0, "the heading line belongs to its scene")
        XCTAssertEqual(ScriptCore.sceneIndex(for: 15, in: scenes), 0, "last line before the next heading")
        XCTAssertEqual(ScriptCore.sceneIndex(for: 16, in: scenes), 1)
        XCTAssertEqual(ScriptCore.sceneIndex(for: 999, in: scenes), 1)
        XCTAssertEqual(ScriptCore.sceneIndex(for: 5, in: []), -1)
        let late = [SceneHeading(number: 1, line: 3, title: "X", page: 1)]
        XCTAssertEqual(ScriptCore.sceneIndex(for: 2, in: late), -1, "before the first heading")
    }
}
