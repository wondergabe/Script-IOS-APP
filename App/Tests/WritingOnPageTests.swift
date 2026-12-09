import PencilKit
import XCTest
@testable import ScriptStudy

final class WritingOnPageTests: XCTestCase {

    // MARK: pen colours

    func testPenUsesTheChosenColour() throws {
        for colour in PenColor.allCases {
            let tool = try XCTUnwrap(InkCanvas.pencilKitTool(for: .pen, pen: colour) as? PKInkingTool)
            XCTAssertEqual(tool.inkType, .pen)
            XCTAssertEqual(tool.color, colour.uiColor, colour.label)
        }
    }

    func testHighlighterAndEraserIgnoreThePenColour() {
        XCTAssertEqual((InkCanvas.pencilKitTool(for: .highlighter, pen: .blue) as? PKInkingTool)?.inkType, .marker)
        XCTAssertTrue(InkCanvas.pencilKitTool(for: .eraser, pen: .blue) is PKEraserTool)
    }

    func testEveryPenColourHasALabel() {
        XCTAssertEqual(PenColor.allCases.map(\.label), ["Black", "Red", "Blue"])
    }

    // MARK: notes in the margin

    func testMarginNotesSitBesideTheirLines() {
        let placed = MarginLayout.place([(id: "a", lineTop: 100, height: 30), (id: "b", lineTop: 300, height: 30)], pageBottom: 780)
        XCTAssertEqual(placed.map(\.top), [100, 300])
    }

    func testMarginNotesNeverOverlap() {
        let placed = MarginLayout.place([(id: "a", lineTop: 100, height: 40), (id: "b", lineTop: 112, height: 40), (id: "c", lineTop: 124, height: 20)], pageBottom: 780)
        XCTAssertEqual(placed.map(\.id), ["a", "b", "c"])
        for (x, y) in zip(placed, placed.dropFirst()) { XCTAssertGreaterThanOrEqual(y.top, x.top + x.height) }
    }

    func testMarginNotesStayOnThePage() {
        let placed = MarginLayout.place([(id: "a", lineTop: 760, height: 40), (id: "b", lineTop: 770, height: 40)], pageBottom: 780)
        XCTAssertTrue(placed.allSatisfy { $0.top + $0.height <= 780 }, "\(placed)")
        for (x, y) in zip(placed, placed.dropFirst()) { XCTAssertGreaterThanOrEqual(y.top, x.top + x.height) }
    }
}
