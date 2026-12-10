import ScriptCore
import XCTest
@testable import ScriptStudy

final class ScriptPageTests: XCTestCase {
    let doc = ScriptCore.fromText("EXT. PORCH - DAY\n\nMarco sits.\n", name: "porch.fountain")

    func testPagesRememberWhereEachLineCameFrom() {
        let page = ScriptPage.split(doc.lines)[0]
        XCTAssertEqual(page.lines.count, page.lineIndices.count)
        XCTAssertEqual(page.lineIndices.map { doc.lines[$0] }, page.lines)
    }

    func testATapPicksTheLineUnderIt() {
        let page = ScriptPage.split(doc.lines)[0]
        let top = ScriptPage.margin.y
        XCTAssertEqual(page.lineIndex(atY: top + 1).map { doc.lines[$0].text }, "EXT. PORCH - DAY")
        XCTAssertEqual(page.lineIndex(atY: top + ScriptPage.lineHeight * 2 + 6).map { doc.lines[$0].text }, "Marco sits.")
        XCTAssertNil(page.lineIndex(atY: top - 1), "the top margin has no line")
        XCTAssertNil(page.lineIndex(atY: 780), "below the last line")
    }
}
