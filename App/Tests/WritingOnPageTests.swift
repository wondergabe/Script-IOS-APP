import PencilKit
import XCTest
@testable import ScriptStudy

final class WritingOnPageTests: XCTestCase {

    // MARK: pen colours

    /// PencilKit stores ink in sRGB, so compare the colours as light-mode sRGB components.
    private func rgba(_ c: UIColor) -> [Int] {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        c.resolvedColor(with: UITraitCollection(userInterfaceStyle: .light)).getRed(&r, green: &g, blue: &b, alpha: &a)
        return [r, g, b, a].map { Int(($0 * 255).rounded()) }
    }

    func testPenUsesTheChosenColour() throws {
        for colour in PenColor.allCases {
            let tool = try XCTUnwrap(InkCanvas.pencilKitTool(for: .pen, pen: colour) as? PKInkingTool)
            XCTAssertEqual(tool.inkType, .pen)
            XCTAssertEqual(rgba(tool.color), rgba(colour.uiColor), colour.label)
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
