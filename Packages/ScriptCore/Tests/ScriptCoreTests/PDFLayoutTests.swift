import XCTest
@testable import ScriptCore

private func I(_ text: String, _ x: Double, _ y: Double, _ width: Double) -> TextItem {
    TextItem(text: text, x: x, y: y, width: width, height: 12)
}

/// PDF pages laid out as lines. The golden output below was produced by the web app's own `SCRIPT.build`
/// (run in Node) from the same items, so the two apps read a PDF identically.
final class PDFLayoutTests: XCTestCase {

    static let pages: [[TextItem]] = [
        [
            I("THE", 237.6, 500, 21.6),
            I("HERNANDEZ", 266.4, 500, 64.8),
            I("HOUSE", 338.4, 500, 36),
            I("Written", 270, 470, 50.4),
            I("by", 327.6, 470, 14.4),
            I("Gabe", 270, 458, 28.8),
            I("Ramos", 306, 458, 36),
        ],
        [
            I("INT.", 108, 720, 28.8),
            I("KITCHEN", 144, 720, 50.4),
            I("-", 201.6, 720, 7.2),
            I("NIGHT", 216, 720, 36),
            I("Abuela", 108, 696, 43.2),
            I("stirs", 158.4, 696, 36),
            I("a", 201.6, 696, 7.2),
            I("pot.", 216, 696, 28.8),
            I("Steam", 252, 696, 36),
            I("fogs", 295.2, 696, 28.8),
            I("the", 331.2, 696, 21.6),
            I("window.", 360, 696, 50.4),
            I("Marco", 108, 684, 36),
            I("watches", 151.2, 684, 50.4),
            I("from", 208.8, 684, 28.8),
            I("the", 244.8, 684, 21.6),
            I("door.", 273.6, 684, 36),
            I("MARCO", 259.2, 660, 36),
            I("(quietly)", 216, 648, 64.8),
            I("Is", 180, 636, 14.4),
            I("it", 201.6, 636, 14.4),
            I("ready?", 223.2, 636, 43.2),
            I("ABUELA", 259.2, 612, 43.2),
            I("When", 180, 600, 28.8),
            I("it's", 216, 600, 28.8),
            I("ready.", 252, 600, 43.2),
            I("CUT", 446.4, 552, 21.6),
            I("TO:", 471.6, 552.5, 21.6),
            I("2.", 504, 36, 14.4),
        ],
        [
            I("3.", 504, 756, 14.4),
            I("EXT.", 108, 720, 28.8),
            I("PORCH", 144, 720, 36),
            I("-", 187.2, 720, 7.2),
            I("DAY", 201.6, 720, 21.6),
            I("Marco", 108, 696, 36),
            I("sits", 151.2, 696, 28.8),
            I("alone.", 187.2, 696, 43.2),
            I("He", 108, 684, 14.4),
            I("listens", 129.6, 684, 50.4),
            I("to", 187.2, 684, 14.4),
            I("the", 208.8, 684, 21.6),
            I("street.", 237.6, 684, 50.4),
        ],
    ]

    static let goldenLines: [ScriptLine] = [
        L("", .page, 1),
        L("                  THE HERNANDEZ HOUSE", .text, 1),
        L("                       Written by", .text, 1),
        L("                       Gabe Ramos", .text, 1),
        L("", .page, 2),
        L("INT. KITCHEN - NIGHT", .scene, 2),
        L("Abuela stirs a pot. Steam fogs the window.", .text, 2),
        L("Marco watches from the door.", .text, 2),
        L("                     MARCO", .text, 2),
        L("               (quietly)", .text, 2),
        L("          Is it ready?", .text, 2),
        L("                     ABUELA", .text, 2),
        L("          When it's ready.", .text, 2),
        L("", .blank, 2),
        L("                                               CUT TO:", .text, 2),
        L("", .blank, 2),
        L("", .blank, 2),
        L("                                                       2.", .pageNumber, 2),
        L("", .page, 3),
        L("                                                       3.", .pageNumber, 3),
        L("", .blank, 3),
        L("EXT. PORCH - DAY", .scene, 3),
        L("Marco sits alone.", .text, 3),
        L("He listens to the street.", .text, 3),
    ]

    static let goldenScenes: [SceneHeading] = [
        SceneHeading(number: 1, line: 5, title: "INT. KITCHEN - NIGHT", page: 2),
        SceneHeading(number: 2, line: 21, title: "EXT. PORCH - DAY", page: 3),
    ]

    func testMatchesTheWebAppLineForLine() {
        let d = ScriptCore.build(Self.pages)
        XCTAssertEqual(d.lines.count, Self.goldenLines.count)
        for (got, want) in zip(d.lines, Self.goldenLines) { XCTAssertEqual(got, want) }
        XCTAssertEqual(d.scenes, Self.goldenScenes)
        XCTAssertEqual(d.maxColumns, 54)
    }

    func testItemOrderInThePDFDoesNotMatter() {
        XCTAssertEqual(ScriptCore.build(Self.pages.map { $0.reversed() }).lines, Self.goldenLines)
    }

    func testTextBeforeTheFirstSceneBecomesAnOpening() {
        let pages: [[TextItem]] = [
            [I("TITLE", 108, 700, 36)],
            [I("A", 108, 720, 7.2), I("dog", 108, 708, 21.6), I("barks.", 108, 696, 43.2), I("INT.", 108, 672, 28.8), I("HALL", 144, 672, 28.8)],
        ]
        let d = ScriptCore.build(pages)
        XCTAssertEqual(d.scenes.first?.title, "OPENING")
        XCTAssertEqual(d.scenes.first?.number, 0)
        XCTAssertEqual(d.scenes.last?.title, "INT. HALL")
    }

    func testPagesWithoutTextGiveNoLines() {
        XCTAssertEqual(ScriptCore.build([[], [I("   ", 108, 700, 21.6)]]).lines.filter { $0.kind == .text }, [])
    }
}
