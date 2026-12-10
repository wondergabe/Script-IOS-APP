import ScriptCore
import UIKit
import XCTest
@testable import ScriptStudy

final class ScriptFontTests: XCTestCase {
    func testCourierPrimeIsBundledAndKeepsCouriersWidth() throws {
        ScriptFont.register()
        for name in [ScriptFont.regular, ScriptFont.bold] {
            let font = try XCTUnwrap(UIFont(name: name, size: 12), "\(name) didn't register")
            let width = ("M" as NSString).size(withAttributes: [.font: font]).width
            // Highlights, notes and ink are placed on a 7.2 pt grid; the page must still land on it.
            XCTAssertEqual(width, HighlightSnap.characterWidth, accuracy: 0.02, name)
        }
    }
}

final class HoverPreviewTests: XCTestCase {
    func testOnlyAHoveringPencilShowsThePreview() {
        XCTAssertTrue(HoverPreview.shows(zOffset: 0.4, prefersPreview: true))
        XCTAssertFalse(HoverPreview.shows(zOffset: 0, prefersPreview: true), "a trackpad pointer has no height")
        XCTAssertFalse(HoverPreview.shows(zOffset: 0.4, prefersPreview: false), "the writer turned previews off")
    }
}

final class XRayCardModelTests: XCTestCase {
    let doc = ScriptCore.fromText("""
    EXT. PORCH - DAY

    Marco sits.

    INT. KITCHEN - NIGHT

    Abuela cooks.
    """, name: "porch.fountain")

    func testAnX_rayNoteBecomesACardForItsScene() throws {
        let heading = try XCTUnwrap(doc.lines.firstIndex { $0.text.contains("KITCHEN") })
        var note = try XCTUnwrap(ScriptNote(on: heading, in: doc, script: "s", color: .blue))
        note.text = "Mine first\n\n\(SceneXRay.marker)\nWants: dinner\nObstacle: Marco\nChange: none"
        let card = try XCTUnwrap(XRayCardModel(note: note, document: doc))
        XCTAssertEqual(card.sceneTitle, "INT. KITCHEN - NIGHT")
        XCTAssertEqual(card.parts.map(\.label), ["Wants", "Obstacle", "Change"])
        XCTAssertEqual(card.ownWords, "Mine first")
    }

    func testAnOrdinaryNoteIsNotACard() throws {
        let line = try XCTUnwrap(doc.lines.firstIndex { $0.text.contains("Marco sits") })
        var note = try XCTUnwrap(ScriptNote(on: line, in: doc, script: "s", color: .yellow))
        note.text = "Just mine"
        XCTAssertNil(XRayCardModel(note: note, document: doc))
    }
}
