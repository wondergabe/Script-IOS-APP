@testable import ScriptCore

/// Builds a line the way the web app's tests do: `L(text, kind, page)`.
func L(_ text: String, _ kind: ScriptLine.Kind = .text, _ page: Int = 1) -> ScriptLine {
    ScriptLine(kind, text, page: page)
}

enum Fixtures {
    /// Same lines as test/t_chars.js in the web app.
    static let kitchenAndDock: [ScriptLine] = [
        L("INT. KITCHEN -- NIGHT", .scene), L("", .blank),
        L("Nora pours coffee. The radio hums."), L("", .blank),
        L("                     NORA"), L("          We leave at midnight."), L("", .blank),
        L("                     SAM (O.S.)"), L("          (calling)"), L("          Not without the keys."), L("", .blank),
        L("                     NORA (CONT\u{2019}D)"), L("          Then find them."), L("", .blank),
        L("                                                  CUT TO:"), L("", .blank),
        L("EXT. DOCK -- DAY", .scene), L("", .blank),
        L("A GULL screams overhead."), L("", .blank),
        L("                     SAM"), L("          Found them."), L("", .blank),
        L("                     THE END"),
    ]
    static let kitchenAndDockScenes: [SceneHeading] = [
        SceneHeading(number: 1, line: 0, title: "INT. KITCHEN -- NIGHT", page: 1),
        SceneHeading(number: 2, line: 16, title: "EXT. DOCK -- DAY", page: 1),
    ]

    /// Same lines as test/t_tr.js: a wrapped action line and a speech that crosses a page break.
    static let tableRead: [ScriptLine] = [
        L("INT. KITCHEN -- NIGHT", .scene), L("", .blank),
        L("Nora pours coffee. The radio"), L("hums."), L("", .blank),
        L("                     NORA"), L("          We leave at midnight."), L("", .blank),
        L("                     SAM (O.S.)"), L("          (calling)"), L("          Not without the keys."), L("", .blank),
        L("", .page, 2), L("                                                         2.", .pageNumber, 2),
        L("                     NORA (CONT\u{2019}D)"), L("          Then find them."), L("", .blank),
        L("                                                  CUT TO:"), L("", .blank),
    ]

    /// Same text as test/fixtures/hernandez.fountain (invented sample).
    static let hernandezFountain = """
    Title: The Hernandez House
    Author: Gabe

    INT. KITCHEN - NIGHT

    Abuela stirs a pot. Steam fogs the window. The radio plays something old and *very* loud that nobody turns down because nobody ever does in this house.

    [[note to self: cut?]]

    MARCO
    (quietly)
    She knows.

    ABUELA (O.S.)
    Of course I know.

    CUT TO:

    ===

    EXT. PORCH - DAY

    Marco sits alone.

    ABUELA
    Eat something.

    """

    static let garageFDX = """
    <?xml version="1.0" encoding="UTF-8"?><FinalDraft DocumentType="Script"><Content>
    <Paragraph Type="Scene Heading"><Text>INT. GARAGE - NIGHT</Text></Paragraph>
    <Paragraph Type="Action"><Text>Marco opens the hood. </Text><Text Style="Bold">Nothing.</Text></Paragraph>
    <Paragraph Type="Character"><Text>MARCO</Text></Paragraph>
    <Paragraph Type="Parenthetical"><Text>(to himself)</Text></Paragraph>
    <Paragraph Type="Dialogue"><Text>Dad &amp; his cars.</Text></Paragraph>
    </Content></FinalDraft>
    """

    /// Editor blocks used for the export golden tests. Outputs were produced by the web app's
    /// SCRIPT.toFountain / SCRIPT.toFdx so both apps write identical files.
    static let exportBlocks: [Block] = [
        Block(.scene, "int. kitchen - night"), Block(.action, "Abuela stirs a pot."),
        Block(.character, "marco"), Block(.parenthetical, "quietly"), Block(.dialogue, "She knows & so do I."),
        Block(.transition, "cut to:"), Block(.scene, "the porch"), Block(.transition, "fade out"), Block(.action, "  "),
    ]
}
