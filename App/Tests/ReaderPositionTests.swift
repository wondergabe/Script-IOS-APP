import ScriptCore
import XCTest
@testable import ScriptStudy

final class ReaderPositionTests: XCTestCase {
    let scenes = [
        SceneHeading(number: 1, line: 3, title: "EXT. PORCH - DAY", page: 1),
        SceneHeading(number: 2, line: 40, title: "INT. KITCHEN - NIGHT", page: 3),
        SceneHeading(number: 3, line: 90, title: "EXT. ROAD - LATER", page: 3),
    ]

    func testThePageIsInTheSceneItsFirstLineBelongsTo() {
        XCTAssertEqual(ReaderPosition.scene(page: 1, firstLine: 0, scenes: scenes)?.number, 1, "the title lines before the first heading")
        XCTAssertEqual(ReaderPosition.scene(page: 2, firstLine: 20, scenes: scenes)?.number, 1, "a scene runs on over the page break")
        XCTAssertEqual(ReaderPosition.scene(page: 3, firstLine: 38, scenes: scenes)?.number, 1, "scene 1 is still running at the top of page 3")
        XCTAssertEqual(ReaderPosition.scene(page: 3, firstLine: 40, scenes: scenes)?.number, 2, "not the last scene to start on the page")
        XCTAssertEqual(ReaderPosition.scene(page: 9, firstLine: 400, scenes: scenes)?.number, 3)
    }

    func testNoSceneOnAPageBeforeTheFirstHeading() {
        let later = [SceneHeading(number: 1, line: 70, title: "INT. CAR", page: 2)]
        XCTAssertNil(ReaderPosition.scene(page: 1, firstLine: 0, scenes: later))
        XCTAssertNil(ReaderPosition.scene(page: 1, firstLine: 0, scenes: []))
    }

    func testCaptionSaysWhereTheWriterIs() {
        XCTAssertEqual(ReaderPosition.caption(page: 3, pageCount: 112), "Page 3 of 112")
        XCTAssertEqual(ReaderPosition.caption(page: 1, pageCount: 1), "Page 1 of 1")
    }

    func testLibrarySummaryCountsPagesAndScenes() {
        XCTAssertEqual(ReaderPosition.summary(pages: 112, scenes: 48), "112 pages · 48 scenes")
        XCTAssertEqual(ReaderPosition.summary(pages: 1, scenes: 1), "1 page · 1 scene")
        XCTAssertEqual(ReaderPosition.summary(pages: 2, scenes: 0), "2 pages · no scenes")
    }
}

final class ClaudeConnectionTests: XCTestCase {
    func testNoKeyIsNotConnected() {
        XCTAssertEqual(ClaudeConnection(savedKey: nil), .notConnected)
    }

    func testASavedKeyIsConnectedAndShowsOnlyItsEnd() {
        XCTAssertEqual(ClaudeConnection(savedKey: "sk-ant-abc123DEF456ghi789"), .connected(masked: "•••• i789"))
    }

    func testTheStatusNeverHoldsTheKey() {
        let status = ClaudeConnection(savedKey: "sk-ant-abc123DEF456ghi789")
        XCTAssertFalse(String(describing: status).contains("abc123"))
    }
}
