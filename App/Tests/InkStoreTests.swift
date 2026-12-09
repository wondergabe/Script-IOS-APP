import PencilKit
import ScriptCore
import XCTest
@testable import ScriptStudy

final class InkStoreTests: XCTestCase {
    var folder: URL!
    var store: InkStore!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("ink-\(UUID().uuidString)", isDirectory: true)
        store = InkStore(folder: folder)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func stroke(at x: CGFloat) -> PKDrawing {
        let points = [CGPoint(x: x, y: 100), CGPoint(x: x + 40, y: 120)].map {
            PKStrokePoint(location: $0, timeOffset: 0, size: CGSize(width: 2, height: 2), opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2)
        }
        return PKDrawing(strokes: [PKStroke(ink: PKInk(.pen, color: .red), path: PKStrokePath(controlPoints: points, creationDate: Date()))])
    }

    func testNothingSavedLoadsEmpty() {
        XCTAssertTrue(store.load(script: "abc").isEmpty)
    }

    func testSaveThenLoadKeepsEveryPage() throws {
        try store.save([1: stroke(at: 10), 3: stroke(at: 200)], script: "abc")
        let loaded = InkStore(folder: folder).load(script: "abc")
        XCTAssertEqual(Set(loaded.keys), [1, 3])
        XCTAssertEqual(loaded[1]?.strokes.count, 1)
        XCTAssertEqual(loaded[3]?.bounds.minX ?? 0, stroke(at: 200).bounds.minX, accuracy: 0.5)
    }

    func testEmptyPagesAreNotKept() throws {
        try store.save([1: stroke(at: 10), 2: PKDrawing()], script: "abc")
        XCTAssertEqual(Set(store.load(script: "abc").keys), [1])
    }

    func testScriptsDoNotShareInk() throws {
        try store.save([1: stroke(at: 10)], script: "one")
        XCTAssertTrue(store.load(script: "two").isEmpty)
    }

    func testSavingAgainReplaces() throws {
        try store.save([1: stroke(at: 10)], script: "abc")
        try store.save([2: stroke(at: 10)], script: "abc")
        XCTAssertEqual(Set(store.load(script: "abc").keys), [2])
    }

    /// The invariant: ink is never lost. A file that can't be read is set aside, not overwritten by the next save.
    func testUnreadableFileIsSetAsideNotOverwritten() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("not ink".utf8).write(to: store.fileURL(script: "abc"))
        XCTAssertTrue(store.load(script: "abc").isEmpty)
        try store.save([1: stroke(at: 10)], script: "abc")
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        XCTAssertEqual(names.filter { $0.contains("unreadable") }.count, 1, "the unreadable file is kept beside the new one")
    }

    func testScriptKeyFollowsTheText() {
        let a = ScriptCore.fromText("EXT. PORCH - DAY\n\nMarco sits.\n", name: "a.fountain")
        let sameText = ScriptCore.fromText("EXT. PORCH - DAY\n\nMarco sits.\n", name: "renamed.fountain")
        let edited = ScriptCore.fromText("EXT. PORCH - NIGHT\n\nMarco sits.\n", name: "a.fountain")
        XCTAssertEqual(InkStore.key(for: a), InkStore.key(for: sameText), "renaming the file keeps its ink")
        XCTAssertNotEqual(InkStore.key(for: a), InkStore.key(for: edited))
        XCTAssertFalse(InkStore.key(for: a).contains("/"))
    }
}
