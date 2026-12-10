import PencilKit
import ScriptCore
import XCTest
@testable import ScriptStudy

final class SceneXRayTests: XCTestCase {
    let doc = ScriptCore.fromText("""
    Title: Porch

    A dog barks somewhere.

    EXT. PORCH - DAY

    Marco sits, turning a key over in his hand.

    ABUELA (O.S.)
    Marco! Dinner.

    MARCO
    In a minute.

    INT. KITCHEN - NIGHT

    Abuela sets two plates. Only one gets used.
    """, name: "porch.fountain")

    private func line(containing s: String) -> Int { doc.lines.firstIndex { $0.text.contains(s) }! }

    func testACircleInsideASceneTakesTheWholeScene() throws {
        let scene = try XCTUnwrap(SceneXRay.scene(around: [line(containing: "Dinner")], in: doc))
        XCTAssertEqual(scene.heading, line(containing: "EXT. PORCH"))
        XCTAssertEqual(scene.lines, line(containing: "EXT. PORCH")..<line(containing: "INT. KITCHEN"))
        XCTAssertEqual(scene.title, "EXT. PORCH - DAY")
    }

    func testTheLastSceneRunsToTheEnd() throws {
        let scene = try XCTUnwrap(SceneXRay.scene(around: [line(containing: "two plates")], in: doc))
        XCTAssertEqual(scene.lines.upperBound, doc.lines.count)
    }

    func testTextBeforeTheFirstHeadingIsTheOpening() throws {
        let scene = try XCTUnwrap(SceneXRay.scene(around: [line(containing: "dog barks")], in: doc))
        XCTAssertEqual(scene.lines.upperBound, line(containing: "EXT. PORCH"))
        XCTAssertEqual(scene.heading, line(containing: "dog barks"))
    }

    func testACircleOverBlankSpaceFindsNothing() {
        XCTAssertNil(SceneXRay.scene(around: [], in: doc))
    }

    func testPromptHoldsOnlyThatScene() throws {
        let scene = try XCTUnwrap(SceneXRay.scene(around: [line(containing: "Dinner")], in: doc))
        let prompt = SceneXRay.prompt(for: scene, in: doc)
        XCTAssertTrue(prompt.contains("Marco! Dinner."))
        XCTAssertTrue(prompt.contains("EXT. PORCH - DAY"))
        XCTAssertFalse(prompt.contains("two plates"))
        XCTAssertFalse(prompt.contains("dog barks"))
        XCTAssertTrue(SceneXRay.system.contains("Wants"))
        XCTAssertTrue(SceneXRay.system.contains("Obstacle"))
        XCTAssertTrue(SceneXRay.system.contains("Change"))
    }

    func testTheAnswerBecomesAMarginNoteOnTheHeading() throws {
        let scene = try XCTUnwrap(SceneXRay.scene(around: [line(containing: "Dinner")], in: doc))
        let note = try XCTUnwrap(SceneXRay.note(answer: "  Wants: dinner to wait.\nObstacle: Abuela.\nChange: none.  \n", for: scene, in: doc, script: "abc", existing: nil))
        XCTAssertEqual(note.start.line, scene.heading)
        XCTAssertEqual(note.text, "Claude X-ray\nWants: dinner to wait.\nObstacle: Abuela.\nChange: none.")
    }

    func testAnXRayKeepsTheWritersOwnNote() throws {
        let scene = try XCTUnwrap(SceneXRay.scene(around: [line(containing: "Dinner")], in: doc))
        var mine = try XCTUnwrap(ScriptNote(on: scene.heading, in: doc, script: "abc", color: .pink))
        mine.text = "Love this opening image."
        let note = try XCTUnwrap(SceneXRay.note(answer: "Wants: x", for: scene, in: doc, script: "abc", existing: mine))
        XCTAssertEqual(note.id, mine.id)
        XCTAssertEqual(note.color, .pink)
        XCTAssertEqual(note.text, "Love this opening image.\n\nClaude X-ray\nWants: x")
    }

    func testASecondXRayReplacesTheFirst() throws {
        let scene = try XCTUnwrap(SceneXRay.scene(around: [line(containing: "Dinner")], in: doc))
        var mine = try XCTUnwrap(ScriptNote(on: scene.heading, in: doc, script: "abc", color: .pink))
        mine.text = "Mine.\n\nClaude X-ray\nWants: old"
        let note = try XCTUnwrap(SceneXRay.note(answer: "Wants: new", for: scene, in: doc, script: "abc", existing: mine))
        XCTAssertEqual(note.text, "Mine.\n\nClaude X-ray\nWants: new")
    }

    func testRowsUnderACircleAreFound() {
        let page = ScriptPage.split(doc.lines)[0]
        let top = ScriptPage.margin.y
        let rows = page.lineIndices(fromY: top + ScriptPage.lineHeight * 2 + 3, toY: top + ScriptPage.lineHeight * 4 - 3)
        XCTAssertEqual(rows, Array(page.lineIndices[2...3]))
        XCTAssertEqual(page.lineIndices(fromY: 0, toY: 10), [])
    }

    func testXRayIsATool() {
        XCTAssertEqual(InkTool.xray.label, "Scene X-ray")
        XCTAssertEqual((InkCanvas.pencilKitTool(for: .xray) as? PKInkingTool)?.inkType, .marker)
        let back = PencilTap.after(PencilTap.after(InkToolState(current: .xray, previous: .pen), preference: .switchEraser), preference: .switchEraser)
        XCTAssertEqual(back.current, .xray, "double-tap to the eraser and back returns to the X-ray")
    }
}
