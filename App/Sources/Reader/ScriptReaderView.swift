import PencilKit
import ScriptCore
import SwiftUI

/// A script shown as real pages (US Letter, Courier 12, 54 lines), with a Pencil ink layer on each page.
struct ScriptReaderView: View {
    let document: ScriptDocument
    var inkStore = InkStore.standard
    var noteStore = NoteStore.standard

    @Environment(\.scenePhase) private var scenePhase
    @State private var tools = InkToolState.start
    @State private var ink: [Int: PKDrawing] = [:]
    @State private var inkLoaded = false
    @State private var pendingSave: Task<Void, Never>?
    @State private var saveFailed = false
    // In memory on purpose: UserDefaults is a "required reason" API that App Store Connect rejects without a privacy manifest.
    @State private var fingerDraws = false
    @State private var notes: [ScriptNote] = []
    @State private var pen = PenColor.red
    @Environment(\.undoManager) private var undoManager
    @State private var editing: EditingNote?
    @State private var showingNotes = false
    @State private var scrollTarget: Int?
    @State private var notesSaveFailed = false
    @State private var xraying: String?
    @State private var xrayFailure: String?
    @State private var showingScenes = false
    @State private var zoom: CGFloat = 1
    @GestureState private var pinch: CGFloat = 1

    private var pages: [ScriptPage] { ScriptPage.split(document.lines) }

    var body: some View {
        GeometryReader { geo in
            let fit = min(1.6, max(0.4, (geo.size.width - 32) / ScriptPage.size.width))
            let scale = fit * ReaderZoom.clamped(zoom * pinch)
            ScrollViewReader { proxy in
                ScrollView(zoom > 1 ? [.vertical, .horizontal] : .vertical) {
                    LazyVStack(spacing: 24) {
                        ForEach(pages) { page in
                            PageView(page: page, drawing: binding(for: page.number), tool: tools.current, pen: pen, fingerDraws: fingerDraws,
                                     notes: notesByLine, onTapLine: tapLine, onCircleLines: xray,
                                     onHighlight: { highlight($0, on: page) })
                                .scaleEffect(scale, anchor: .topLeading)
                                .frame(width: ScriptPage.size.width * scale, height: ScriptPage.size.height * scale, alignment: .topLeading)
                                .id(page.number)
                        }
                    }
                    .frame(minWidth: geo.size.width)
                    .padding(.vertical, 24)
                }
                // Two fingers pinch to zoom; the ink is drawn in page coordinates, so it stays on its words.
                .simultaneousGesture(
                    MagnifyGesture()
                        .updating($pinch) { value, state, _ in state = value.magnification }
                        .onEnded { value in zoom = ReaderZoom.clamped(zoom * value.magnification) }
                )
                .onChange(of: scrollTarget) { _, page in
                    guard let page else { return }
                    withAnimation { proxy.scrollTo(page, anchor: .top) }
                    scrollTarget = nil
                }
            }
        }
        .background(Color(.secondarySystemBackground))
        .background(PencilDoubleTapReader { tools = PencilTap.after(tools, preference: $0) })
        .navigationTitle(document.title ?? "Script")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItemGroup(placement: .primaryAction) { toolPicker } }
        .task { loadInk(); notes = noteStore.load(script: inkKey) }
        .sheet(isPresented: $showingScenes) {
            SceneList(rows: SceneSummary.rows(for: document, notes: notes, inkBounds: ink.mapValues { $0.strokes.map(\.renderBounds) }),
                      onGo: { scrollTarget = $0 })
        }
        .sheet(item: $editing) { item in
            NoteEditor(note: item.note, isNew: item.isNew, onSave: saveNote, onDelete: { deleteNote(item.note) })
        }
        .sheet(isPresented: $showingNotes) {
            NotesList(notes: notes, onGo: { scrollTarget = $0.page },
                      onEdit: { note in editing = EditingNote(note: note, isNew: false) },
                      onDelete: deleteNote)
        }
        .overlay(alignment: .bottom) {
            if let xraying {
                Label("Claude is reading \(xraying)…", systemImage: "sparkle.magnifyingglass")
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .background(.regularMaterial, in: Capsule())
                    .padding(.bottom, 24)
                    .accessibilityAddTraits(.updatesFrequently)
            }
        }
        .alert("Scene X-ray didn't work", isPresented: Binding(get: { xrayFailure != nil }, set: { if !$0 { xrayFailure = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(xrayFailure ?? "") }
        .alert("Couldn't save your notes", isPresented: $notesSaveFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Your notes are still here. The app will try again with your next change.")
        }
        .onDisappear { saveInkNow() }
        .onChange(of: scenePhase) { _, phase in if phase != .active { saveInkNow() } }
        .alert("Couldn't save your ink", isPresented: $saveFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Your marks are still on the page. The app will try again with your next stroke.")
        }
    }

    private var inkKey: String { InkStore.key(for: document) }

    /// The note on each line a note covers; a later note wins where two overlap.
    private var notesByLine: [Int: ScriptNote] {
        var out: [Int: ScriptNote] = [:]
        for note in notes { for line in note.start.line...note.end.line { out[line] = note } }
        return out
    }

    /// A highlighter swipe: snap it to whole words and keep it as a highlight. Hold a finger on it to add words or tags.
    private func highlight(_ swipe: CGRect, on page: ScriptPage) {
        guard let note = HighlightSnap.note(swipe: swipe, on: page, in: document, script: inkKey, color: .yellow) else { return }
        saveNote(note)
    }

    /// A finger held on a line opens its note, or starts one; the Pencil keeps writing throughout.
    private func tapLine(_ line: Int) {
        if let existing = notesByLine[line] { editing = EditingNote(note: existing, isNew: false); return }
        guard let note = ScriptNote(on: line, in: document, script: inkKey, color: .yellow) else { return }
        editing = EditingNote(note: note, isNew: true)
    }

    /// Circled lines: ask Claude about their scene and write the answer beside its heading.
    private func xray(_ lines: [Int]) {
        guard xraying == nil, let scene = SceneXRay.scene(around: lines, in: document) else { return }
        xraying = scene.title
        Task {
            defer { xraying = nil }
            do {
                let answer = try await SceneXRay.ask(scene, in: document)
                if let note = SceneXRay.note(answer: answer, for: scene, in: document, script: inkKey, existing: notesByLine[scene.heading]) {
                    saveNote(note)
                }
            } catch {
                xrayFailure = error.localizedDescription
            }
        }
    }

    private func saveNote(_ note: ScriptNote) {
        notes.removeAll { $0.id == note.id }
        notes.append(note)
        notes.sort()
        persistNotes()
    }

    private func deleteNote(_ note: ScriptNote) {
        notes.removeAll { $0.id == note.id }
        persistNotes()
    }

    private func persistNotes() {
        do { try noteStore.save(notes, script: inkKey) } catch { notesSaveFailed = true }
    }

    private func loadInk() {
        guard !inkLoaded else { return }
        ink = inkStore.load(script: inkKey)
        inkLoaded = true
    }

    /// Saves a second after the last stroke, so a burst of writing is one write.
    private func scheduleSave() {
        pendingSave?.cancel()
        pendingSave = Task { @MainActor in
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            saveInkNow()
        }
    }

    private func saveInkNow() {
        pendingSave?.cancel()
        pendingSave = nil
        guard inkLoaded else { return }  // never write over saved ink before it has been read
        do { try inkStore.save(ink, script: inkKey) } catch { saveFailed = true }
    }

    private var toolPicker: some View {
        HStack(spacing: 4) {
            ForEach(InkTool.allCases) { tool in
                Button { tools = tools.choosing(tool) } label: {
                    Image(systemName: tool.systemImage).frame(minWidth: 44, minHeight: 44)
                }
                .foregroundStyle(tools.current == tool ? Color.accentColor : Color.secondary)
                .background(tools.current == tool ? Color.accentColor.opacity(0.15) : .clear, in: RoundedRectangle(cornerRadius: 8))
                .accessibilityLabel(tool.label)
                .accessibilityAddTraits(tools.current == tool ? .isSelected : [])
            }
            Menu {
                Picker("Pen colour", selection: $pen) {
                    ForEach(PenColor.allCases) { Label($0.label, systemImage: "circle.fill").tag($0) }
                }
            } label: {
                Image(systemName: "circle.fill")
                    .foregroundStyle(Color(pen.uiColor))
                    .overlay(Circle().strokeBorder(.secondary, lineWidth: 1))
                    .frame(minWidth: 44, minHeight: 44)
            }
            .accessibilityLabel("Pen colour")
            .accessibilityValue(pen.label)
            Button { undoManager?.undo() } label: { Image(systemName: "arrow.uturn.backward").frame(minWidth: 44, minHeight: 44) }
                .accessibilityLabel("Undo")
            Button { undoManager?.redo() } label: { Image(systemName: "arrow.uturn.forward").frame(minWidth: 44, minHeight: 44) }
                .accessibilityLabel("Redo")
            Toggle(isOn: $fingerDraws) { Image(systemName: "hand.draw").frame(minWidth: 44, minHeight: 44) }
                .toggleStyle(.button)
                .accessibilityLabel("Draw with finger")
                .accessibilityHint("When off, a finger scrolls, and holding a finger on a line adds a note.")
            if zoom > 1 {
                Button { withAnimation { zoom = 1 } } label: {
                    Image(systemName: "arrow.down.right.and.arrow.up.left").frame(minWidth: 44, minHeight: 44)
                }
                .accessibilityLabel("Fit page to width")
            }
            Button { showingScenes = true } label: {
                Image(systemName: "list.number").frame(minWidth: 44, minHeight: 44)
            }
            .accessibilityLabel("Scenes")
            Button { showingNotes = true } label: {
                Image(systemName: "list.bullet.rectangle").frame(minWidth: 44, minHeight: 44)
            }
            .accessibilityLabel("All notes")
        }
    }

    private func binding(for page: Int) -> Binding<PKDrawing> {
        Binding(get: { ink[page] ?? PKDrawing() }, set: { ink[page] = $0; scheduleSave() })
    }
}

/// One printed page of lines.
struct ScriptPage: Identifiable {
    static let size = CGSize(width: 612, height: 792)  // US Letter in points
    static let margin = CGPoint(x: 108, y: 72)  // 1.5 inch binding edge, 1 inch top
    static let lineHeight: CGFloat = 12

    let number: Int
    var lines: [ScriptLine]
    /// Index in the document of each line in `lines`.
    var lineIndices: [Int] = []
    var id: Int { number }

    /// Groups lines by the page markers the layout inserted.
    static func split(_ lines: [ScriptLine]) -> [ScriptPage] {
        var pages: [ScriptPage] = []
        for (index, line) in lines.enumerated() {
            if line.kind == .page { pages.append(ScriptPage(number: line.page, lines: [])); continue }
            if line.kind == .pageNumber { continue }
            if pages.isEmpty { pages.append(ScriptPage(number: line.page, lines: [])) }
            pages[pages.count - 1].lines.append(line)
            pages[pages.count - 1].lineIndices.append(index)
        }
        return pages
    }
}

struct PageView: View {
    let page: ScriptPage
    @Binding var drawing: PKDrawing
    let tool: InkTool
    let pen: PenColor
    let fingerDraws: Bool
    let notes: [Int: ScriptNote]
    let onTapLine: (Int) -> Void
    var onCircleLines: ([Int]) -> Void = { _ in }
    var onHighlight: (CGRect) -> Void = { _ in }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Rectangle().fill(Color(.systemBackground)).shadow(color: .black.opacity(0.15), radius: 4, y: 1)
            Text("\(page.number).")
                .font(.custom("Courier", size: 12))
                .foregroundStyle(.secondary)
                .position(x: ScriptPage.size.width - 72, y: 42)
                .accessibilityLabel("Page \(page.number)")
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(page.lines.enumerated()), id: \.offset) { row, line in
                    let note = notes[page.lineIndices[row]]
                    Text(line.text.isEmpty ? " " : line.text)
                        .font(.custom("Courier", size: 12).weight(line.kind == .scene ? .bold : .regular))
                        .frame(height: ScriptPage.lineHeight, alignment: .leading)
                        .fixedSize()
                        .background(alignment: .leading) {
                            if let note, let span = note.span(onLine: page.lineIndices[row], text: line.text) {
                                // Highlight only the words, not the indentation, as on paper.
                                note.color.swatch.opacity(0.35)
                                    .frame(width: CGFloat(span.count) * HighlightSnap.characterWidth)
                                    .offset(x: CGFloat(span.lowerBound) * HighlightSnap.characterWidth)
                            }
                        }
                        .overlay(alignment: .leading) {
                            if let note, note.text.isEmpty, note.start.line == page.lineIndices[row] {
                                // Not by colour alone: a mark in the margin shows the line is highlighted.
                                Image(systemName: "highlighter")
                                    .font(.system(size: 9))
                                    .foregroundStyle(.secondary)
                                    .offset(x: -16)
                                    .accessibilityHidden(true)
                            }
                        }
                        .accessibilityHidden(line.kind == .blank)
                        .accessibilityValue(note.map { $0.text.isEmpty ? "Highlighted" : "Note: \($0.text)" } ?? "")
                        .accessibilityAction(named: note == nil ? "Highlight and note" : "Open note") { onTapLine(page.lineIndices[row]) }
                }
            }
            .foregroundStyle(Color.primary)
            .offset(x: ScriptPage.margin.x, y: ScriptPage.margin.y)
            InkCanvas(drawing: $drawing, tool: tool, pen: pen, fingerDraws: fingerDraws,
                      onFingerHold: { point in if let line = page.lineIndex(atY: point.y) { onTapLine(line) } },
                      onCircle: { rect in onCircleLines(page.lineIndices(fromY: rect.minY, toY: rect.maxY)) },
                      onSwipe: onHighlight)
                .accessibilityHidden(true)
            marginNotes
        }
        .frame(width: ScriptPage.size.width, height: ScriptPage.size.height)
    }

    /// Typed notes written in the left margin beside their lines, the way you'd write them on paper.
    private var marginNotes: some View {
        let written = page.lineIndices.enumerated().compactMap { row, index -> (ScriptNote, CGFloat)? in
            guard let note = notes[index], note.start.line == index, !note.text.isEmpty else { return nil }
            return (note, ScriptPage.margin.y + CGFloat(row) * ScriptPage.lineHeight)
        }
        let placed = MarginLayout.place(written.map { (id: $0.0.id, lineTop: $0.1, height: MarginLayout.height(of: $0.0.text)) },
                                        pageBottom: ScriptPage.size.height - 24)
        return ForEach(placed, id: \.id) { spot in
            if let note = written.first(where: { $0.0.id == spot.id })?.0 {
                Button { onTapLine(note.start.line) } label: {
                    Text(note.text)
                        .font(.system(size: MarginLayout.fontSize))
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.leading)
                        .lineLimit(MarginLayout.maxLines)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 3)
                        .frame(width: MarginLayout.width, height: spot.height, alignment: .topLeading)
                        .background(note.color.swatch.opacity(0.18), in: RoundedRectangle(cornerRadius: 3))
                        .overlay(alignment: .leading) { Rectangle().fill(note.color.swatch).frame(width: 2) }
                }
                .buttonStyle(.plain)
                .offset(x: MarginLayout.left, y: spot.top)
                .accessibilityLabel("Note on page \(note.page): \(note.text)")
                .accessibilityHint("Opens the note")
            }
        }
    }
}

/// Where typed notes go in the left margin: beside their line, pushed down (or up near the page foot) so none overlap.
enum MarginLayout {
    static let left: CGFloat = 8
    static let width: CGFloat = 90
    static let fontSize: CGFloat = 7
    static let maxLines = 5
    private static let lineGap: CGFloat = 8.5
    private static let charsPerLine = 22

    /// The card height for a note's text, at most `maxLines` lines.
    static func height(of text: String) -> CGFloat {
        let lines = min(maxLines, max(1, Int((Double(text.count) / Double(charsPerLine)).rounded(.up))))
        return CGFloat(lines) * lineGap + 6
    }

    struct Spot: Equatable { var id: String; var top: CGFloat; var height: CGFloat }

    static func place(_ items: [(id: String, lineTop: CGFloat, height: CGFloat)], pageBottom: CGFloat) -> [Spot] {
        var spots: [Spot] = []
        for item in items {
            let top = max(item.lineTop, (spots.last.map { $0.top + $0.height }) ?? 0)
            spots.append(Spot(id: item.id, top: top, height: item.height))
        }
        // Past the foot of the page: walk back up, lifting each note just enough.
        var limit = pageBottom
        for i in spots.indices.reversed() {
            if spots[i].top + spots[i].height > limit { spots[i].top = max(0, limit - spots[i].height) }
            limit = spots[i].top
        }
        return spots
    }
}

extension ScriptPage {
    /// Document indices of the lines drawn between two heights on the page.
    func lineIndices(fromY top: CGFloat, toY bottom: CGFloat) -> [Int] {
        lineIndices.enumerated().filter { row, _ in
            let lineTop = ScriptPage.margin.y + CGFloat(row) * ScriptPage.lineHeight
            return lineTop < bottom && lineTop + ScriptPage.lineHeight > top
        }.map(\.element)
    }

    /// The document index of the line drawn at `y` (page points from the top), or nil outside the text.
    func lineIndex(atY y: CGFloat) -> Int? {
        let row = Int(((y - ScriptPage.margin.y) / ScriptPage.lineHeight).rounded(.down))
        return lineIndices.indices.contains(row) ? lineIndices[row] : nil
    }
}

/// The note open in the editor sheet.
struct EditingNote: Identifiable {
    var note: ScriptNote
    var isNew: Bool
    var id: String { note.id }
}
