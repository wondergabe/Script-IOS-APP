import XCTest
@testable import ScriptCore

/// Port of the web app's test/t_draft.js, plus golden files written by the web app's exporters.
final class ImportExportTests: XCTestCase {

    // MARK: Fountain import

    func testFountainTitleAndScenes() {
        let d = ScriptCore.fromText(Fixtures.hernandezFountain, name: "hernandez.fountain")
        XCTAssertEqual(d.title, "The Hernandez House")
        XCTAssertEqual(d.scenes.map(\.title), ["INT. KITCHEN - NIGHT", "EXT. PORCH - DAY"])
    }

    func testFountainPageBreakStartsNewPage() {
        let d = ScriptCore.fromText(Fixtures.hernandezFountain, name: "hernandez.fountain")
        XCTAssertEqual(d.scenes.map(\.page), [1, 2], "=== starts a new page")
        XCTAssertGreaterThanOrEqual(d.lines.filter { $0.kind == .page }.count, 2)
    }

    func testFountainRemovesNotesAndEmphasisMarkers() {
        let d = ScriptCore.fromText(Fixtures.hernandezFountain, name: "hernandez.fountain")
        XCTAssertFalse(d.lines.contains { $0.text.contains("[[") || $0.text.contains("*very*") })
        XCTAssertTrue(d.lines.contains { $0.text.contains("very loud") }, "the word itself stays")
    }

    func testFountainActionWrapsLikeAPage() {
        let d = ScriptCore.fromText(Fixtures.hernandezFountain, name: "hernandez.fountain")
        let action = d.lines.filter { $0.kind == .text && !$0.text.hasPrefix(" ") }
        XCTAssertFalse(action.isEmpty)
        XCTAssertTrue(action.allSatisfy { $0.text.count <= 62 }, action.map(\.text).joined(separator: "\n"))
    }

    func testFountainCastAndTableRead() throws {
        let d = ScriptCore.fromText(Fixtures.hernandezFountain, name: "hernandez.fountain")
        let cast = ScriptCore.characters(d.lines, scenes: d.scenes)
        XCTAssertEqual(cast.map(\.name).sorted(), ["ABUELA", "MARCO"])
        XCTAssertEqual(cast.first { $0.name == "ABUELA" }?.speeches.count, 2)

        let read = ScriptCore.tableRead(d.lines, from: 0, to: d.lines.count).map { "\($0.who):\($0.text)" }
        guard read.count >= 4 else { return XCTFail("expected at least 4 read parts, got \(read)") }
        XCTAssertEqual(read[0], "HEADING:Interior. Kitchen. Night.")
        XCTAssertTrue(read[1].hasPrefix("ACTION:Abuela stirs a pot."))
        XCTAssertEqual(Array(read[2...3]), ["MARCO:She knows.", "ABUELA:Of course I know."])
        XCTAssertFalse(read.contains { $0.contains("CUT TO") }, "transitions are not read")
    }

    // MARK: Final Draft import

    func testFinalDraftImport() {
        let f = ScriptCore.fromText(Fixtures.garageFDX, name: "garage.fdx")
        XCTAssertEqual(f.title, "garage", "file name without extension")
        XCTAssertEqual(f.scenes.map(\.title), ["INT. GARAGE - NIGHT"])
        XCTAssertEqual(
            ScriptCore.tableRead(f.lines, from: 0, to: f.lines.count).map { "\($0.who):\($0.text)" },
            ["HEADING:Interior. Garage. Night.", "ACTION:Marco opens the hood. Nothing.", "MARCO:Dad & his cars."]
        )
    }

    func testFinalDraftSniffedWithoutExtension() {
        XCTAssertEqual(ScriptCore.fromText(Fixtures.garageFDX, name: "untitled").scenes.count, 1)
    }

    func testEmptyTextGivesOnePageAndNoScenes() {
        let d = ScriptCore.fromText("", name: "blank.fountain")
        XCTAssertEqual(d.scenes, [])
        XCTAssertEqual(d.lines, [ScriptLine(.page, "", page: 1)])
        XCTAssertEqual(d.title, "blank")
    }

    // MARK: export (golden output from the web app)

    func testFountainExportMatchesWebApp() {
        XCTAssertEqual(
            ScriptCore.toFountain(Fixtures.exportBlocks, title: "The Hernandez House"),
            "Title: The Hernandez House\n\n\nINT. KITCHEN - NIGHT\n\nAbuela stirs a pot.\n\nMARCO\n(quietly)\nShe knows & so do I.\n\nCUT TO:\n\n.THE PORCH\n\n> FADE OUT\n"
        )
    }

    func testFinalDraftExportMatchesWebApp() {
        let expected = """
        <?xml version="1.0" encoding="UTF-8" standalone="no" ?>
        <FinalDraft DocumentType="Script" Template="No" Version="5">
          <Content>
            <Paragraph Type="Scene Heading"><Text>INT. KITCHEN - NIGHT</Text></Paragraph>
            <Paragraph Type="Action"><Text>Abuela stirs a pot.</Text></Paragraph>
            <Paragraph Type="Character"><Text>MARCO</Text></Paragraph>
            <Paragraph Type="Parenthetical"><Text>(quietly)</Text></Paragraph>
            <Paragraph Type="Dialogue"><Text>She knows &amp; so do I.</Text></Paragraph>
            <Paragraph Type="Transition"><Text>CUT TO:</Text></Paragraph>
            <Paragraph Type="Scene Heading"><Text>THE PORCH</Text></Paragraph>
            <Paragraph Type="Transition"><Text>FADE OUT</Text></Paragraph>
          </Content>
          <TitlePage>
            <Content>
              <Paragraph Alignment="Center" Type="Title"><Text>A &lt;B&gt;</Text></Paragraph>
            </Content>
          </TitlePage>
        </FinalDraft>

        """
        XCTAssertEqual(ScriptCore.toFDX(Fixtures.exportBlocks, title: "A <B>"), expected)
    }

    func testFountainRoundTripKeepsElements() {
        let back = ScriptCore.fountainBlocks(ScriptCore.toFountain(Fixtures.exportBlocks, title: "X"))
        XCTAssertEqual(back, [
            Block(.scene, "INT. KITCHEN - NIGHT"), Block(.action, "Abuela stirs a pot."),
            Block(.character, "MARCO"), Block(.parenthetical, "(quietly)"), Block(.dialogue, "She knows & so do I."),
            Block(.transition, "CUT TO:"), Block(.scene, "THE PORCH"), Block(.transition, "FADE OUT"),
        ])
    }

    // MARK: page layout (golden output from the web app)

    func testLayoutIndentsWrapsAndMapsLinesToBlocks() {
        let long = "This is a long line of dialogue that has to wrap across more than one line on the page for sure."
        let d = ScriptCore.fromBlocks([Block(.scene, "INT. A - DAY"), Block(.character, "NORA"), Block(.dialogue, long), Block(.action, "Done.")])
        XCTAssertEqual(d.lines, [
            ScriptLine(.page, "", page: 1),
            ScriptLine(.scene, "INT. A - DAY", page: 1, block: 0),
            ScriptLine(.blank, "", page: 1),
            ScriptLine(.text, "                     NORA", page: 1, block: 1),
            ScriptLine(.text, "          This is a long line of dialogue", page: 1, block: 2),
            ScriptLine(.text, "          that has to wrap across more than", page: 1, block: 2),
            ScriptLine(.text, "          one line on the page for sure.", page: 1, block: 2),
            ScriptLine(.blank, "", page: 1),
            ScriptLine(.text, "Done.", page: 1, block: 3),
        ])
        XCTAssertEqual(d.scenes, [SceneHeading(number: 1, line: 1, title: "INT. A - DAY", page: 1)])
    }

    func testLayoutStartsNewPageAfter54Lines() {
        let d = ScriptCore.fromBlocks((0..<60).map { Block(.action, "Line \($0)") })
        XCTAssertEqual(d.lines.count, 122)
        XCTAssertEqual(d.lines.filter { $0.kind == .page }.count, 3)
        XCTAssertEqual(d.lines.last?.page, 3)
        XCTAssertEqual(d.scenes, [])
    }

    func testLayoutAddsOpeningSceneForTextBeforeFirstHeading() {
        let d = ScriptCore.fromBlocks([Block(.action, "Cold open."), Block(.scene, "EXT. ROAD - DAY")])
        XCTAssertEqual(d.scenes, [
            SceneHeading(number: 0, line: 1, title: "OPENING", page: 1),
            SceneHeading(number: 1, line: 3, title: "EXT. ROAD - DAY", page: 1),
        ])
    }

    func testCompactForPromptsMatchesWebApp() {
        let long = "This is a long line of dialogue that has to wrap across more than one line on the page for sure."
        let d = ScriptCore.fromBlocks([Block(.scene, "INT. A - DAY"), Block(.character, "NORA"), Block(.dialogue, long), Block(.action, "Done.")])
        XCTAssertEqual(
            ScriptCore.compact(d.lines, from: 0, to: d.lines.count, sceneNumbers: [1: 7]),
            "[p. 1]\n[Sc 7] INT. A - DAY\n\nNORA\nThis is a long line of dialogue\nthat has to wrap across more than\none line on the page for sure.\n\nDone."
        )
    }
}
