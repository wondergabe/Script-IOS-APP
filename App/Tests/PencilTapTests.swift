import XCTest
@testable import ScriptStudy

/// The Apple Pencil double-tap rule. The web app could never see this gesture; here it's the reason for the app.
final class PencilTapTests: XCTestCase {

    func testSwitchEraserGoesFromPenToEraser() {
        let s = PencilTap.after(InkToolState(current: .pen, previous: .pen), preference: .switchEraser)
        XCTAssertEqual(s, InkToolState(current: .eraser, previous: .pen))
    }

    func testSwitchEraserComesBackToTheToolYouWereUsing() {
        let onEraser = PencilTap.after(InkToolState(current: .highlighter, previous: .pen), preference: .switchEraser)
        XCTAssertEqual(onEraser.current, .eraser)
        XCTAssertEqual(PencilTap.after(onEraser, preference: .switchEraser).current, .highlighter)
    }

    func testSwitchEraserFromEraserWithNoEarlierToolGoesToPen() {
        let s = PencilTap.after(InkToolState(current: .eraser, previous: .eraser), preference: .switchEraser)
        XCTAssertEqual(s.current, .pen)
    }

    func testSwitchPreviousSwapsTools() {
        let s = PencilTap.after(InkToolState(current: .pen, previous: .highlighter), preference: .switchPrevious)
        XCTAssertEqual(s, InkToolState(current: .highlighter, previous: .pen))
    }

    func testIgnoreLeavesToolAlone() {
        let start = InkToolState(current: .pen, previous: .highlighter)
        XCTAssertEqual(PencilTap.after(start, preference: .ignore), start)
    }

    func testOtherSettingsFallBackToEraserToggle() {
        // There is no colour palette to show, so a palette or shortcut setting toggles the eraser instead.
        let s = PencilTap.after(InkToolState(current: .pen, previous: .pen), preference: .other)
        XCTAssertEqual(s.current, .eraser)
    }

    func testChoosingAToolRemembersThePreviousOne() {
        let s = InkToolState(current: .pen, previous: .pen).choosing(.highlighter)
        XCTAssertEqual(s, InkToolState(current: .highlighter, previous: .pen))
        XCTAssertEqual(s.choosing(.highlighter), s, "choosing the current tool changes nothing")
    }
}
