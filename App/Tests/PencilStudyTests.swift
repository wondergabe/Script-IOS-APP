import ScriptCore
import XCTest
@testable import ScriptStudy

final class PencilStudyTests: XCTestCase {
    let doc = ScriptCore.fromText("""
    EXT. PORCH - DAY

    Marco sits, turning a key over in his hand.

    MARCO
    I'm not hungry. I'm never hungry when she cooks like that.

    INT. KITCHEN - NIGHT

    Abuela sets two plates. Only one gets used.
    """, name: "porch.fountain")

    lazy var page = ScriptPage.split(doc.lines)[0]
    private func row(containing s: String) -> Int { page.lines.firstIndex { $0.text.contains(s) }! }
    private func line(containing s: String) -> Int { doc.lines.firstIndex { $0.text.contains(s) }! }
    private func y(ofRow r: Int) -> CGFloat { ScriptPage.margin.y + CGFloat(r) * ScriptPage.lineHeight }
    private func x(ofColumn c: Int) -> CGFloat { ScriptPage.margin.x + CGFloat(c) * 7.2 }

    // MARK: snapping highlighter

    func testARoughSwipeSnapsToWholeWords() throws {
        let r = row(containing: "Marco sits")
        // From the middle of "sits," to the middle of "key": a little high and a little short, as a hand draws it.
        let swipe = CGRect(x: x(ofColumn: 8), y: y(ofRow: r) - 2, width: x(ofColumn: 22) - x(ofColumn: 8), height: 13)
        let note = try XCTUnwrap(HighlightSnap.note(swipe: swipe, on: page, in: doc, script: "abc", color: .yellow))
        XCTAssertEqual(note.quote, "sits, turning a key")
        XCTAssertEqual(note.start.line, line(containing: "Marco sits"))
        XCTAssertEqual(note.end.line, note.start.line)
    }

    func testASwipeOverTwoLinesOfDialogueTakesBoth() throws {
        let first = row(containing: "I'm not hungry")
        let swipe = CGRect(x: x(ofColumn: 9), y: y(ofRow: first) + 2, width: 300, height: ScriptPage.lineHeight * 2 - 4)
        let note = try XCTUnwrap(HighlightSnap.note(swipe: swipe, on: page, in: doc, script: "abc", color: .yellow))
        XCTAssertEqual(note.start.line, line(containing: "I'm not hungry"))
        XCTAssertEqual(note.end.line, note.start.line + 1)
        XCTAssertTrue(note.quote.hasPrefix("I'm not hungry."), note.quote)
        XCTAssertFalse(note.quote.contains("  "), "indentation isn't quoted")
    }

    func testASwipeOverEmptySpaceMakesNothing() {
        let blank = page.lines.firstIndex { $0.kind == .blank }!
        XCTAssertNil(HighlightSnap.note(swipe: CGRect(x: 120, y: y(ofRow: blank) + 3, width: 200, height: 6), on: page, in: doc, script: "abc", color: .yellow))
        XCTAssertNil(HighlightSnap.note(swipe: CGRect(x: 10, y: 10, width: 40, height: 6), on: page, in: doc, script: "abc", color: .yellow))
    }

    func testHighlightSpansEachLineItCovers() throws {
        let first = row(containing: "I'm not hungry")
        let swipe = CGRect(x: x(ofColumn: 9), y: y(ofRow: first) + 2, width: 300, height: ScriptPage.lineHeight * 2 - 4)
        let note = try XCTUnwrap(HighlightSnap.note(swipe: swipe, on: page, in: doc, script: "abc", color: .yellow))
        let l1 = doc.lines[note.start.line].text, l2 = doc.lines[note.end.line].text
        XCTAssertEqual(note.span(onLine: note.start.line, text: l1)?.lowerBound, note.start.offset)
        XCTAssertEqual(note.span(onLine: note.end.line, text: l2)?.upperBound, note.end.offset)
        XCTAssertNil(note.span(onLine: note.end.line + 1, text: "x"))
        XCTAssertTrue(note.covers(line: note.end.line))
    }

    // MARK: tags

    func testNotesCarryTagsAndOldFilesStillLoad() throws {
        var note = try XCTUnwrap(ScriptNote(on: line(containing: "Marco sits"), in: doc, script: "abc", color: .yellow))
        note.tags = ["Subtext", "Setup"]
        let back = try JSONDecoder().decode(ScriptNote.self, from: JSONEncoder().encode(note))
        XCTAssertEqual(back.tags, ["Subtext", "Setup"])
        let old = #"{"type":"ann","script":"abc","id":"a-1","s":{"l":2,"o":0},"e":{"l":2,"o":5},"color":"yellow","quote":"Marco","note":"","page":1,"created":1}"#
        XCTAssertEqual(try JSONDecoder().decode(ScriptNote.self, from: Data(old.utf8)).tags, [])
    }

    func testTagsAreTidied() {
        XCTAssertEqual(NoteTags.adding("  subtext ", to: ["Setup"]), ["Setup", "Subtext"])
        XCTAssertEqual(NoteTags.adding("SETUP", to: ["Setup"]), ["Setup"], "no duplicates, whatever the case")
        XCTAssertEqual(NoteTags.adding("   ", to: ["Setup"]), ["Setup"])
    }

    // MARK: scene summary

    func testSceneSummaryCountsMarksNotesAndXRays() throws {
        var typed = try XCTUnwrap(ScriptNote(on: line(containing: "Marco sits"), in: doc, script: "abc", color: .yellow))
        typed.text = "The key again."
        let highlight = try XCTUnwrap(ScriptNote(on: line(containing: "not hungry"), in: doc, script: "abc", color: .yellow))
        var xray = try XCTUnwrap(ScriptNote(on: line(containing: "INT. KITCHEN"), in: doc, script: "abc", color: .blue))
        xray.text = "Claude X-ray\nWants: x"
        let kitchenRow = row(containing: "two plates")
        let ink: [Int: [CGRect]] = [1: [CGRect(x: 200, y: y(ofRow: kitchenRow), width: 30, height: 8),
                                        CGRect(x: 20, y: y(ofRow: kitchenRow) + 1, width: 10, height: 10)]]
        let rows = SceneSummary.rows(for: doc, notes: [typed, highlight, xray], inkBounds: ink)
        XCTAssertEqual(rows.map(\.scene.title), ["EXT. PORCH - DAY", "INT. KITCHEN - NIGHT"])
        XCTAssertEqual(rows.map(\.notes), [1, 0])
        XCTAssertEqual(rows.map(\.highlights), [1, 0])
        XCTAssertEqual(rows.map(\.xrays), [0, 1])
        XCTAssertEqual(rows.map(\.marks), [0, 2], "ink in the margin counts for the line beside it")
        XCTAssertEqual(rows.map(\.pages), [1, 1])
    }

    // MARK: zoom

    func testZoomStaysBetweenFitAndFourTimes() {
        XCTAssertEqual(ReaderZoom.clamped(0.5), 1)
        XCTAssertEqual(ReaderZoom.clamped(2.5), 2.5)
        XCTAssertEqual(ReaderZoom.clamped(9), 4)
    }
}
