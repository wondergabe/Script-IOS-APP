import ScriptCore
import XCTest
@testable import ScriptStudy

final class SceneBreakdownTests: XCTestCase {
    let doc = ScriptCore.fromText("""
    EXT. PORCH - DAY

    Marco sits, turning a key over in his hand.

    MARCO
    I'm not hungry.

    ABUELA (O.S.)
    You will be.

    INT. KITCHEN - NIGHT

    Abuela sets two plates. Only one gets used.

    INT./EXT. CAR - CONTINUOUS

    The engine coughs.
    """, name: "porch.fountain")

    // MARK: headings

    func testAHeadingSplitsIntoSettingLocationAndTime() {
        let h = SceneBreakdown.Heading("INT. KITCHEN - NIGHT")
        XCTAssertEqual(h.setting, "INT.")
        XCTAssertEqual(h.location, "KITCHEN")
        XCTAssertEqual(h.time, "NIGHT")
    }

    func testTheTimeIsAfterTheLastDashSoALocationMayHaveDashesInIt() {
        let h = SceneBreakdown.Heading("EXT. MAIN ST - HARDWARE STORE - DAY")
        XCTAssertEqual(h.location, "MAIN ST - HARDWARE STORE")
        XCTAssertEqual(h.time, "DAY")
    }

    func testIntExtAndAHeadingWithNoTimeAreKept() {
        let both = SceneBreakdown.Heading("INT./EXT. CAR - CONTINUOUS")
        XCTAssertEqual(both.setting, "INT./EXT.")
        XCTAssertEqual(both.location, "CAR")
        let bare = SceneBreakdown.Heading("INT. ATTIC")
        XCTAssertEqual(bare.location, "ATTIC")
        XCTAssertEqual(bare.time, "")
    }

    func testDayAndNightAreReadFromTheTime() {
        XCTAssertEqual(SceneBreakdown.Heading("EXT. PORCH - DUSK").light, .night)
        XCTAssertEqual(SceneBreakdown.Heading("EXT. PORCH - MORNING").light, .day)
        XCTAssertEqual(SceneBreakdown.Heading("INT. CAR - CONTINUOUS").light, .unknown)
    }

    // MARK: eighths

    func testEighthsRoundToTheNearestEighthAndNeverBelowOne() {
        XCTAssertEqual(SceneBreakdown.eighths(lines: 1), 1)
        XCTAssertEqual(SceneBreakdown.eighths(lines: 54), 8)
        XCTAssertEqual(SceneBreakdown.eighths(lines: 54 + 20), 11)
    }

    func testEighthsAreWrittenTheWayAProducerReadsThem() {
        XCTAssertEqual(SceneBreakdown.pageLength(3), "3/8")
        XCTAssertEqual(SceneBreakdown.pageLength(8), "1")
        XCTAssertEqual(SceneBreakdown.pageLength(11), "1 3/8")
        XCTAssertEqual(SceneBreakdown.pageLength(4), "4/8")
    }

    // MARK: rows

    func testEachSceneListsItsLengthTimeAndSpeakingCast() {
        let rows = SceneBreakdown.rows(for: doc)
        XCTAssertEqual(rows.map(\.heading.location), ["PORCH", "KITCHEN", "CAR"])
        XCTAssertEqual(rows[0].cast, ["MARCO", "ABUELA"])
        XCTAssertEqual(rows[1].cast, [])
        XCTAssertEqual(rows[0].heading.light, .day)
        XCTAssertGreaterThanOrEqual(rows[0].eighths, rows[1].eighths)
        XCTAssertTrue(rows.allSatisfy { $0.eighths >= 1 })
    }

    func testTheBreakdownExportsAsCSVWithQuotedFields() {
        let csv = SceneBreakdown.csv(SceneBreakdown.rows(for: doc))
        let lines = csv.split(separator: "\n").map(String.init)
        XCTAssertEqual(lines[0], "Scene,Page,Length,Int/Ext,Location,Time,Cast")
        XCTAssertEqual(lines.count, 4)
        XCTAssertTrue(lines[1].hasSuffix(",\"MARCO, ABUELA\""), lines[1])
    }
}
