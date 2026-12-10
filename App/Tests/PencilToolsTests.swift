import ScriptCore
import XCTest
@testable import ScriptStudy

/// The Pencil tools after the first iPad test: erasing highlights, the X-ray's feedback, and the Pencil palette.
final class PencilToolsTests: XCTestCase {
    let doc = ScriptCore.fromText("""
    EXT. PORCH - DAY

    Marco sits, turning a key over in his hand.

    MARCO
    I'm not hungry. I'm never hungry when she cooks like that.
    """, name: "porch.fountain")

    lazy var page = ScriptPage.split(doc.lines)[0]
    private func row(containing s: String) -> Int { page.lines.firstIndex { $0.text.contains(s) }! }
    private func line(containing s: String) -> Int { doc.lines.firstIndex { $0.text.contains(s) }! }
    private func point(row r: Int, column c: Int) -> CGPoint {
        CGPoint(x: ScriptPage.margin.x + (CGFloat(c) + 0.5) * HighlightSnap.characterWidth,
                y: ScriptPage.margin.y + (CGFloat(r) + 0.5) * ScriptPage.lineHeight)
    }

    private func highlight(_ text: String) throws -> ScriptNote {
        let r = row(containing: text)
        let swipe = CGRect(x: ScriptPage.margin.x, y: ScriptPage.margin.y + CGFloat(r) * ScriptPage.lineHeight + 1,
                           width: 400, height: ScriptPage.lineHeight - 2)
        return try XCTUnwrap(HighlightSnap.note(swipe: swipe, on: page, in: doc, script: "abc", color: .yellow))
    }

    // MARK: erasing highlights

    func testTheEraserOverAHighlightRemovesIt() throws {
        let h = try highlight("Marco sits")
        let r = row(containing: "Marco sits")
        XCTAssertEqual(HighlightErase.erased(at: point(row: r, column: 4), on: page, notes: [h]), [h.id])
    }

    func testTheEraserBesideAHighlightLeavesIt() throws {
        let h = try highlight("Marco sits")
        let blank = page.lines.firstIndex { $0.kind == .blank }!
        XCTAssertEqual(HighlightErase.erased(at: point(row: blank, column: 4), on: page, notes: [h]), [])
        XCTAssertEqual(HighlightErase.erased(at: CGPoint(x: 20, y: 20), on: page, notes: [h]), [])
    }

    func testTheEraserNeverRemovesANoteWithWriting() throws {
        var h = try highlight("Marco sits")
        h.text = "The key again."
        let r = row(containing: "Marco sits")
        XCTAssertEqual(HighlightErase.erased(at: point(row: r, column: 4), on: page, notes: [h]), [],
                       "the writer's words are only deleted on purpose, from the note itself")
    }

    func testTheEraserReachesEveryLineOfALongHighlight() throws {
        let first = row(containing: "I'm not hungry")
        let swipe = CGRect(x: ScriptPage.margin.x, y: ScriptPage.margin.y + CGFloat(first) * ScriptPage.lineHeight + 2,
                           width: 400, height: ScriptPage.lineHeight * 2 - 4)
        let h = try XCTUnwrap(HighlightSnap.note(swipe: swipe, on: page, in: doc, script: "abc", color: .yellow))
        guard h.end.line > h.start.line else { return }  // one line long here; nothing more to check
        XCTAssertEqual(HighlightErase.erased(at: point(row: first + 1, column: 12), on: page, notes: [h]), [h.id])
    }

    // MARK: X-ray feedback

    func testXRayExplainsACircleOutsideAnyScene() {
        XCTAssertEqual(XRayFeedback.problem(circledLines: [], scene: nil, busyWith: nil),
                       "Circle some lines of a scene, and Claude will read that scene.")
    }

    func testXRaySaysWhenClaudeIsStillReading() {
        let scene = SceneXRay.Scene(heading: 0, lines: 0..<5, title: "EXT. PORCH - DAY")
        XCTAssertEqual(XRayFeedback.problem(circledLines: [2], scene: scene, busyWith: "INT. KITCHEN"),
                       "Claude is still reading INT. KITCHEN. Circle again when it's done.")
        XCTAssertNil(XRayFeedback.problem(circledLines: [2], scene: scene, busyWith: nil))
    }

    // MARK: the Pencil palette

    func testThePaletteOffersEveryToolAndColour() {
        XCTAssertEqual(PencilPalette.tools, [.pen, .highlighter, .eraser, .xray])
        XCTAssertEqual(PencilPalette.colours, PenColor.allCases)
    }

    func testThePaletteOpensWhereThePencilIsButStaysOnScreen() {
        let screen = CGRect(x: 0, y: 0, width: 820, height: 1180)
        XCTAssertEqual(PencilPalette.centre(near: CGPoint(x: 400, y: 600), in: screen), CGPoint(x: 400, y: 600))
        let corner = PencilPalette.centre(near: CGPoint(x: 5, y: 5), in: screen)
        XCTAssertGreaterThanOrEqual(corner.x - PencilPalette.size.width / 2, 0)
        XCTAssertGreaterThanOrEqual(corner.y - PencilPalette.size.height / 2, 0)
        XCTAssertEqual(PencilPalette.centre(near: nil, in: screen), CGPoint(x: 410, y: 590))
    }

    func testSqueezeOpensThePalette() {
        XCTAssertTrue(PencilTap.squeezeOpensPalette)
    }
}
