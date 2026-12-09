import XCTest
@testable import ScriptStudy

final class DraftImportTests: XCTestCase {

    func testFountainFileOpens() throws {
        let data = Data("Title: Porch\n\nEXT. PORCH - DAY\n\nMarco sits.\n".utf8)
        let d = try DraftImport.document(from: data, fileName: "porch.fountain")
        XCTAssertEqual(d.title, "Porch")
        XCTAssertEqual(d.scenes.map(\.title), ["EXT. PORCH - DAY"])
    }

    func testByteOrderMarkIsIgnored() throws {
        let data = Data([0xEF, 0xBB, 0xBF]) + Data("EXT. PORCH - DAY\n\nMarco sits.\n".utf8)
        XCTAssertEqual(try DraftImport.document(from: data, fileName: "a.txt").scenes.map(\.title), ["EXT. PORCH - DAY"])
    }

    func testLatin1TextStillOpens() throws {
        let data = try XCTUnwrap("EXT. CAF\u{c9} - DAY\n\nAbuela waits.\n".data(using: .isoLatin1))
        XCTAssertEqual(try DraftImport.document(from: data, fileName: "a.txt").scenes.count, 1)
    }

    func testPDFIsRecognisedButNotYetSupported() {
        XCTAssertThrowsError(try DraftImport.document(from: Data("%PDF-1.7\n".utf8), fileName: "x.pdf")) {
            XCTAssertEqual($0 as? DraftImport.Failure, .pdfNotYetSupported)
        }
    }

    func testEmptyFileIsRejected() {
        XCTAssertThrowsError(try DraftImport.document(from: Data(), fileName: "x.fountain")) {
            XCTAssertEqual($0 as? DraftImport.Failure, .empty)
        }
    }

    func testFailuresExplainWhatToDo() {
        XCTAssertTrue(DraftImport.Failure.pdfNotYetSupported.localizedDescription.contains("Fountain"))
    }
}
