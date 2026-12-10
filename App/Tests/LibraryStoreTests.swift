import XCTest
@testable import ScriptStudy

final class LibraryStoreTests: XCTestCase {
    var folder: URL!
    var store: LibraryStore!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("library-\(UUID().uuidString)", isDirectory: true)
        store = LibraryStore(folder: folder)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private let fountain = Data("Title: Porch\n\nEXT. PORCH - DAY\n\nMarco sits.\n".utf8)

    func testAnEmptyLibraryLoadsNothing() {
        XCTAssertEqual(store.load(), [])
    }

    func testAnAddedScriptIsThereAfterRelaunch() throws {
        let entry = try store.add(fileName: "porch.fountain", data: fountain)
        let reopened = LibraryStore(folder: folder)
        XCTAssertEqual(reopened.load(), [entry])
        XCTAssertEqual(try reopened.data(for: entry), fountain, "the script's own bytes are kept, so it reads exactly as written")
        XCTAssertEqual(entry.lastPage, 1)
    }

    func testTheSameFileAddedTwiceIsOneEntryMovedToTheTop() throws {
        let first = try store.add(fileName: "porch.fountain", data: fountain)
        _ = try store.add(fileName: "other.fountain", data: Data("EXT. ROAD - NIGHT\n\nRain.\n".utf8))
        let again = try store.add(fileName: "porch.fountain", data: fountain)
        XCTAssertEqual(again.id, first.id)
        XCTAssertEqual(store.load().map(\.fileName), ["porch.fountain", "other.fountain"])
    }

    func testThePageTheWriterWasOnIsRemembered() throws {
        let entry = try store.add(fileName: "porch.fountain", data: fountain)
        try store.setLastPage(7, for: entry.id)
        XCTAssertEqual(LibraryStore(folder: folder).load().first?.lastPage, 7)
    }

    func testOpeningMovesAScriptToTheTop() throws {
        let porch = try store.add(fileName: "porch.fountain", data: fountain)
        _ = try store.add(fileName: "other.fountain", data: Data("EXT. ROAD - NIGHT\n\nRain.\n".utf8))
        try store.markOpened(porch.id)
        XCTAssertEqual(store.load().first?.id, porch.id)
    }

    func testRemovingTakesTheCopyAway() throws {
        let entry = try store.add(fileName: "porch.fountain", data: fountain)
        try store.remove(entry.id)
        XCTAssertEqual(store.load(), [])
        XCTAssertThrowsError(try store.data(for: entry))
    }

    func testAnUnreadableIndexIsSetAsideNotOverwritten() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: folder.appendingPathComponent("library.json"))
        XCTAssertEqual(store.load(), [])
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        XCTAssertTrue(names.contains { $0.hasPrefix("library.unreadable-") }, "\(names)")
    }

    func testProgressIsThePageOverThePageCount() {
        XCTAssertEqual(LibraryStore.progress(lastPage: 1, pageCount: 100), 0.01, accuracy: 0.0001)
        XCTAssertEqual(LibraryStore.progress(lastPage: 100, pageCount: 100), 1)
        XCTAssertEqual(LibraryStore.progress(lastPage: 9, pageCount: 0), 0)
        XCTAssertEqual(LibraryStore.progress(lastPage: 120, pageCount: 100), 1)
    }
}

final class XRayAnswerTests: XCTestCase {
    func testTheThreeLinesBecomeThreeParts() {
        let parts = XRayAnswer.parts(of: "Wants: Marco wants the store back.\nObstacle: Abuela won't say why it closed.\nChange: He decides to open it.")
        XCTAssertEqual(parts.map(\.label), ["Wants", "Obstacle", "Change"])
        XCTAssertEqual(parts[0].text, "Marco wants the store back.")
        XCTAssertEqual(parts[2].text, "He decides to open it.")
    }

    func testMarkdownAndOddCaseAreTolerated() {
        let parts = XRayAnswer.parts(of: "**Wants:** money\n- obstacle: the bank\n\nCHANGE - nothing changes")
        XCTAssertEqual(parts.map(\.label), ["Wants", "Obstacle", "Change"])
        XCTAssertEqual(parts.map(\.text), ["money", "the bank", "nothing changes"])
    }

    func testAContinuationLineJoinsThePartAboveIt() {
        let parts = XRayAnswer.parts(of: "Wants: a way out\nof the town.\nObstacle: his mother")
        XCTAssertEqual(parts.first?.text, "a way out of the town.")
    }

    func testAnAnswerInAnotherShapeIsShownWhole() {
        let parts = XRayAnswer.parts(of: "The scene is about grief.")
        XCTAssertEqual(parts, [XRayAnswer.Part(label: "Reading", text: "The scene is about grief.")])
    }

    func testTheX_rayIsFoundInsideANoteAfterTheWritersOwnWords() {
        let note = "My own thought\n\n\(SceneXRay.marker)\nWants: money\nObstacle: the bank\nChange: none"
        XCTAssertEqual(XRayAnswer.answer(inNote: note), "Wants: money\nObstacle: the bank\nChange: none")
        XCTAssertEqual(XRayAnswer.ownWords(inNote: note), "My own thought")
        XCTAssertNil(XRayAnswer.answer(inNote: "Just a note"))
    }
}
