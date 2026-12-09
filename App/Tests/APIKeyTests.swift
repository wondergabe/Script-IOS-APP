import XCTest
@testable import ScriptStudy

final class APIKeyTests: XCTestCase {

    func testTrimsWhitespaceAndNewlinesFromPaste() {
        XCTAssertEqual(APIKey.normalized("  sk-ant-abc123DEF456ghi789\n"), "sk-ant-abc123DEF456ghi789")
    }

    func testRejectsEmptyAndBlank() {
        XCTAssertNil(APIKey.normalized(""))
        XCTAssertNil(APIKey.normalized("   \n"))
    }

    func testRejectsSpacesInside() {
        XCTAssertNil(APIKey.normalized("sk-ant-abc 123DEF456ghi789"), "two words pasted together is not a key")
    }

    func testRejectsTooShort() {
        XCTAssertNil(APIKey.normalized("sk-ant-1"))
        XCTAssertNotNil(APIKey.normalized(String(repeating: "a", count: APIKey.minimumLength)))
        XCTAssertNil(APIKey.normalized(String(repeating: "a", count: APIKey.minimumLength - 1)))
    }

    func testMaskedShowsOnlyTheLastFour() {
        XCTAssertEqual(APIKey.masked("sk-ant-abc123DEF456ghi789"), "•••• i789")
        XCTAssertEqual(APIKey.masked("abc"), "••••")
    }
}
