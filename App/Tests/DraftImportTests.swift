import ScriptCore
import UIKit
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

    /// A screenplay PDF drawn the way screenwriting apps print one: Courier 12, 1.5 inch left margin, 12 pt lines.
    private func screenplayPDF(_ pages: [[(String, CGFloat)]]) -> Data {
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 612, height: 792))
        let font = UIFont(name: "Courier", size: 12)!
        return renderer.pdfData { context in
            for lines in pages {
                context.beginPage()
                for (row, (text, indent)) in lines.enumerated() where !text.isEmpty {
                    (text as NSString).draw(at: CGPoint(x: 108 + indent * 7.2, y: 72 + CGFloat(row) * 12), withAttributes: [.font: font])
                }
            }
        }
    }

    func testPDFScriptOpensAsPages() throws {
        let data = screenplayPDF([
            [("", 0), ("", 0), ("THE HERNANDEZ HOUSE", 18)],
            [("INT. KITCHEN - NIGHT", 0), ("", 0), ("Abuela stirs a pot.", 0), ("", 0), ("MARCO", 22), ("Is it ready?", 10),
             ("", 0), ("ABUELA", 22), ("When it's ready.", 10)],
            [("EXT. PORCH - DAY", 0), ("", 0), ("Marco sits alone.", 0)],
        ])
        let d = try DraftImport.document(from: data, fileName: "Hernandez House.pdf")
        XCTAssertEqual(d.title, "Hernandez House")
        XCTAssertEqual(d.pageCount, 3)
        XCTAssertEqual(d.scenes.map(\.title), ["INT. KITCHEN - NIGHT", "EXT. PORCH - DAY"])
        XCTAssertEqual(d.scenes.map(\.page), [2, 3])
        XCTAssertTrue(d.lines.contains { $0.text == "Abuela stirs a pot." }, d.lines.map(\.text).joined(separator: "\n"))
        let cast = ScriptCore.characters(d.lines, scenes: d.scenes).map(\.name).sorted()
        XCTAssertEqual(cast, ["ABUELA", "MARCO"], "cues and dialogue keep their indentation")
    }

    func testPDFWithoutTextExplainsItIsAScan() {
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 612, height: 792))
        let data = renderer.pdfData { context in
            context.beginPage()
            UIColor.gray.setFill()
            context.fill(CGRect(x: 100, y: 100, width: 300, height: 20))
        }
        XCTAssertThrowsError(try DraftImport.document(from: data, fileName: "scan.pdf")) {
            XCTAssertEqual($0 as? DraftImport.Failure, .pdfHasNoText)
        }
    }

    func testDamagedPDFIsRejected() {
        XCTAssertThrowsError(try DraftImport.document(from: Data("%PDF-1.7\n".utf8), fileName: "x.pdf")) {
            XCTAssertEqual($0 as? DraftImport.Failure, .pdfUnreadable)
        }
    }

    func testEmptyFileIsRejected() {
        XCTAssertThrowsError(try DraftImport.document(from: Data(), fileName: "x.fountain")) {
            XCTAssertEqual($0 as? DraftImport.Failure, .empty)
        }
    }

    func testFailuresExplainWhatToDo() {
        XCTAssertTrue(DraftImport.Failure.pdfHasNoText.localizedDescription.contains("Fountain"))
    }
}
