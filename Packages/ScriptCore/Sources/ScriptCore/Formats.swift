import Foundation

/// A paragraph read from a draft file, before page layout.
enum Paragraph: Equatable {
    case element(ElementType, String)
    case pageBreak
}

extension ScriptCore {

    // MARK: page layout

    static let linesPerPage = 54

    /// JavaScript's word wrap, kept exact so both apps break lines in the same places. (`wrap`)
    static func wrap(_ t: String, _ width: Int) -> [String] {
        var out: [String] = []
        var cur = ""
        for word in Rx.spaces.split(t) {
            if !cur.isEmpty && (cur + " " + word).count > width { out.append(cur); cur = word }
            else { cur = cur.isEmpty ? word : cur + " " + word }
        }
        if !cur.isEmpty { out.append(cur) }
        return out.isEmpty ? [""] : out
    }

    /// Lays paragraphs out like a printed page. Each line keeps the index of its paragraph so the
    /// editor can map a line back to the element it came from. (`layout`)
    static func layout(_ paragraphs: [Paragraph]) -> ScriptDocument {
        var lines: [ScriptLine] = []
        var scenes: [SceneHeading] = []
        var page = 1, onPage = 0
        func newPage() {
            if !lines.isEmpty { page += 1 }
            lines.append(ScriptLine(.page, "", page: page))
            onPage = 0
        }
        func push(_ kind: ScriptLine.Kind, _ text: String, _ block: Int?) {
            if onPage >= linesPerPage { newPage() }
            lines.append(ScriptLine(kind, text, page: page, block: block))
            onPage += 1
        }
        newPage()
        var previous: ElementType? = nil
        for (b, paragraph) in paragraphs.enumerated() {
            guard case let .element(type, t) = paragraph else { newPage(); previous = nil; continue }
            let tight = (type == .dialogue || type == .parenthetical)
                && (previous == .character || previous == .dialogue || previous == .parenthetical)
            if previous != nil && !tight { push(.blank, "", nil) }
            let pad = { (n: Int) in String(repeating: " ", count: n) }
            switch type {
            case .scene:
                push(.scene, t, b)
                let title = t.trimmed
                scenes.append(SceneHeading(number: scenes.count + 1, line: lines.count - 1, title: title.isEmpty ? "(untitled scene)" : title, page: page))
            case .character: push(.text, pad(21) + t, b)
            case .parenthetical: wrap(t, 28).forEach { push(.text, pad(15) + $0, b) }
            case .dialogue: wrap(t, 35).forEach { push(.text, pad(10) + $0, b) }
            case .transition: push(.text, pad(max(40, 60 - t.count)) + t.uppercased(), b)
            case .action: wrap(t, 60).forEach { push(.text, $0, b) }
            }
            previous = type
        }
        if let first = lines.firstIndex(where: { $0.kind == .text || $0.kind == .scene }),
           let firstScene = scenes.first, first < firstScene.line {
            scenes.insert(SceneHeading(number: 0, line: first, title: "OPENING", page: lines[first].page), at: 0)
        }
        return ScriptDocument(lines: lines, scenes: scenes, maxColumns: 61)
    }

    // MARK: reading drafts

    private static let finalDraftTag = Rx(#"<FinalDraft\b"#)
    private static let fdxExtension = Rx(#"\.fdx$"#, ignoreCase: true)
    private static let fileExtension = Rx(#"\.[^.]+$"#)

    /// Reads a Fountain, plain-text or Final Draft (.fdx) draft and lays it out as pages. (`fromText`)
    public static func fromText(_ text: String, name: String) -> ScriptDocument {
        let isFDX = finalDraftTag.test(text) || fdxExtension.test(name)
        var paragraphs: [Paragraph]
        var meta: [String: String] = [:]
        if isFDX { paragraphs = fdxParagraphs(text) } else { (paragraphs, meta) = fountainParagraphs(text) }
        var d = layout(paragraphs)
        d.title = meta["title"] ?? fileExtension.replace(name.isEmpty ? "Draft" : name, "")
        return d
    }

    /// Lays out the writing editor's elements. (`fromBlocks`)
    public static func fromBlocks(_ blocks: [Block]) -> ScriptDocument {
        layout(blocks.map { .element($0.type, $0.text) })
    }

    /// Fountain text as editor elements; page breaks are dropped. (`fountainBlocks`)
    public static func fountainBlocks(_ text: String) -> [Block] {
        fountainParagraphs(text).paragraphs.compactMap {
            if case let .element(type, t) = $0 { return Block(type, t) } else { return nil }
        }
    }

    // MARK: Final Draft

    private static let fdxParagraph = Rx(#"<Paragraph\b([^>]*)>([\s\S]*?)</Paragraph>"#)
    private static let fdxType = Rx(#"Type="([^"]*)""#)
    private static let fdxText = Rx(#"<Text\b[^>]*>([\s\S]*?)</Text>"#)
    private static let numericEntity = Rx(#"&#(\d+);"#)
    private static let fdxTypes: [String: ElementType] = [
        "Scene Heading": .scene, "Action": .action, "Character": .character, "Parenthetical": .parenthetical,
        "Dialogue": .dialogue, "Transition": .transition, "Shot": .scene, "General": .action,
    ]

    /// XML entities, with `&amp;` last so "&amp;lt;" stays "&lt;". (`decode`)
    static func decodeEntities(_ t: String) -> String {
        var s = t.replacingOccurrences(of: "&lt;", with: "<").replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"").replacingOccurrences(of: "&apos;", with: "'")
        for m in numericEntity.matches(s).reversed() {
            guard let whole = m[0], let digits = m[1], let n = UInt32(digits), let scalar = Unicode.Scalar(n),
                  let r = s.range(of: whole, options: .backwards) else { continue }
            s.replaceSubrange(r, with: String(Character(scalar)))
        }
        return s.replacingOccurrences(of: "&amp;", with: "&")
    }

    static func fdxParagraphs(_ xml: String) -> [Paragraph] {
        fdxParagraph.matches(xml).compactMap { m in
            let type = fdxType.exec(m[1] ?? "")?[1] ?? "Action"
            let raw = fdxText.matches(m[2] ?? "").map { $0[1] ?? "" }.joined()
            let text = decodeEntities(raw).collapsedSpaces.trimmed
            return text.isEmpty ? nil : .element(fdxTypes[type] ?? .action, text)
        }
    }

    // MARK: Fountain

    private static let lineEndings = Rx(#"\r\n?"#)
    private static let boneyard = Rx(#"/\*[\s\S]*?\*/"#)
    private static let notes = Rx(#"\[\[[\s\S]*?\]\]"#)
    private static let titlePage = Rx(#"^((?:[A-Za-z ]+:[^\n]*\n(?:[ \t]+[^\n]*\n)*)+)\n"#)
    private static let titleKeys = Rx(#"^(Title|Author|Credit|Source|Draft date|Contact)\s*:"#, ignoreCase: true, multiline: true)
    private static let titleField = Rx(#"^([A-Za-z ]+):\s*(.*)$"#)
    private static let emphasis = Rx(#"\*{1,3}|_(?=\S)|(?<=\S)_"#)
    private static let pageBreakLine = Rx(#"^={3,}$"#)
    private static let sectionOrSynopsis = Rx(#"^#|^=(?!=)"#)
    private static let forcedScene = Rx(#"^\.[^.]"#)
    private static let sceneNumber = Rx(#"\s+#[^#]+#$"#)
    private static let centred = Rx(#"^>.*<$"#)
    private static let transitionLine = Rx(#"^[A-Z0-9 .'’\-]+TO:$"#)
    private static let wrappedParen = Rx(#"^\(.*\)$"#)

    private static func clean(_ x: String) -> String { emphasis.replace(x, "").trimmed }

    static func fountainParagraphs(_ text: String) -> (paragraphs: [Paragraph], meta: [String: String]) {
        var t = notes.replace(boneyard.replace(lineEndings.replace(text, "\n"), ""), "")
        var meta: [String: String] = [:]
        if let tp = titlePage.exec(t), let block = tp[1], titleKeys.test(block), let r = titlePage.firstRange(t) {
            for line in block.components(separatedBy: "\n") {
                if let f = titleField.exec(line), let k = f[1], let v = f[2] { meta[k.trimmed.lowercased()] = v.trimmed }
            }
            t = String(t[r.upperBound...])
        }
        let L = t.components(separatedBy: "\n")
        var out: [Paragraph] = []
        var i = 0
        while i < L.count {
            defer { i += 1 }
            let line = L[i].trimmed
            let prevBlank = i == 0 || L[i - 1].trimmed.isEmpty
            let next = i + 1 < L.count ? L[i + 1].trimmed : ""
            if line.isEmpty { continue }
            if pageBreakLine.test(line) { out.append(.pageBreak); continue }
            if sectionOrSynopsis.test(line) { continue }
            if prevBlank && (Rx.sceneHeading.test(line.uppercased()) || Rx.establishing.test(line) || forcedScene.test(line)) {
                let heading = clean(line.hasPrefix(".") ? String(line.dropFirst()) : line).uppercased()
                out.append(.element(.scene, sceneNumber.replace(heading, "")))
                continue
            }
            if centred.test(line) { out.append(.element(.action, clean(String(line.dropFirst().dropLast())))); continue }
            if (prevBlank && transitionLine.test(line) && next.isEmpty) || line.hasPrefix(">") {
                out.append(.element(.transition, clean(line.hasPrefix(">") ? String(line.dropFirst()) : line)))
                continue
            }
            var cue = line.hasPrefix("@") ? String(line.dropFirst()) : line
            if cue.hasSuffix("^") { cue = String(cue.dropLast()).trimmed }
            let looksLikeCue = line.hasPrefix("@") || (asciiUpperCase.test(cue) && cue == cue.uppercased()
                && !line.hasPrefix("!") && parenthesised.replace(cue, "").trimmed.count <= 38)
            if prevBlank && !next.isEmpty && looksLikeCue {
                out.append(.element(.character, clean(cue)))
                i += 1
                while i < L.count && !L[i].trimmed.isEmpty {
                    let d = L[i].trimmed
                    out.append(wrappedParen.test(d) ? .element(.parenthetical, d) : .element(.dialogue, clean(d)))
                    i += 1
                }
                continue
            }
            // An action paragraph runs until a blank line.
            var parts = [clean(line.hasPrefix("!") ? String(line.dropFirst()) : line)]
            while i + 1 < L.count && !L[i + 1].trimmed.isEmpty { i += 1; parts.append(clean(L[i].trimmed)) }
            out.append(.element(.action, parts.joined(separator: " ")))
        }
        return (out, meta)
    }

    private static let asciiUpperCase = Rx("[A-Z]")
    private static let parenthesised = Rx(#"\(.*?\)"#)
    private static let endsWithTo = Rx(#"TO:$"#, ignoreCase: true)

    // MARK: writing drafts

    /// Fountain text for the editor's elements. (`toFountain`)
    public static func toFountain(_ blocks: [Block], title: String?) -> String {
        var out: [String] = []
        if let title, !title.isEmpty { out += ["Title: \(title)", ""] }
        for b in blocks {
            let x = b.text.trimmed
            if x.isEmpty { continue }
            if b.type == .parenthetical || b.type == .dialogue {
                out.append(b.type == .parenthetical && !x.hasPrefix("(") ? "(\(x))" : x)
                continue
            }
            out.append("")
            switch b.type {
            case .scene: out.append(Rx.sceneHeading.test(x.uppercased()) || Rx.establishing.test(x) ? x.uppercased() : "." + x.uppercased())
            case .character: out.append(x.uppercased())
            case .transition: out.append(endsWithTo.test(x) ? x.uppercased() : "> " + x.uppercased())
            default: out.append(x)
            }
        }
        var joined = out.joined(separator: "\n")
        while joined.hasPrefix("\n") { joined.removeFirst() }
        return joined + "\n"
    }

    /// Final Draft XML for the editor's elements. (`toFdx`)
    public static func toFDX(_ blocks: [Block], title: String?) -> String {
        func x(_ t: String) -> String {
            t.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
                .replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
        }
        let names: [ElementType: String] = [
            .scene: "Scene Heading", .action: "Action", .character: "Character",
            .parenthetical: "Parenthetical", .dialogue: "Dialogue", .transition: "Transition",
        ]
        let paragraphs = blocks.filter { !$0.text.trimmed.isEmpty }.map { b -> String in
            var t = b.text.trimmed
            if b.type == .parenthetical && !t.hasPrefix("(") { t = "(\(t))" }
            if [.scene, .character, .transition].contains(b.type) { t = t.uppercased() }
            return "    <Paragraph Type=\"\(names[b.type] ?? "Action")\"><Text>\(x(t))</Text></Paragraph>"
        }.joined(separator: "\n")
        let shownTitle = (title?.isEmpty == false) ? title! : "Untitled Script"
        return """
        <?xml version="1.0" encoding="UTF-8" standalone="no" ?>
        <FinalDraft DocumentType="Script" Template="No" Version="5">
          <Content>
        \(paragraphs)
          </Content>
          <TitlePage>
            <Content>
              <Paragraph Alignment="Center" Type="Title"><Text>\(x(shownTitle))</Text></Paragraph>
            </Content>
          </TitlePage>
        </FinalDraft>

        """
    }
}
