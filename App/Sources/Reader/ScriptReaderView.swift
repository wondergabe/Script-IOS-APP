import PencilKit
import ScriptCore
import SwiftUI

/// A script shown as real pages (US Letter, Courier Prime 12, 54 lines), with a Pencil ink layer on each page.
struct ScriptReaderView: View {
    let document: ScriptDocument
    var inkStore = InkStore.standard
    var noteStore = NoteStore.standard
    /// The page to open at: where the writer left off.
    var startPage = 1
    /// Called as the page at the top of the screen changes, so the library can remember it.
    var onPageChange: (Int) -> Void = { _ in }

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
    /// The circle Claude is reading, kept on its page until the answer arrives.
    @State private var xrayCircle: (page: Int, rect: CGRect)?
    /// Where a Pencil squeeze opened the palette, in the reader's coordinates.
    @State private var paletteAt: CGPoint?
    /// The page at the top of the screen, for the page indicator.
    @State private var visiblePage: Int?
    /// The X-ray answer open beside the page.
    @State private var xrayCard: XRayCardModel?
    /// False until the reader has gone back to `startPage`, so the first page on screen isn't saved over it.
    @State private var resumed = false
    @GestureState private var pinch: CGFloat = 1

    private var pages: [ScriptPage] { ScriptPage.split(document.lines) }

    var body: some View {
        GeometryReader { geo in
            // Room on the right for the tool rail, so it never covers the page.
            let fit = min(1.6, max(0.4, (geo.size.width - 140) / ScriptPage.size.width))
            let scale = fit * ReaderZoom.clamped(zoom * pinch)
            ScrollViewReader { proxy in
                ScrollView(zoom > 1 ? [.vertical, .horizontal] : .vertical) {
                    LazyVStack(spacing: 24) {
                        ForEach(pages) { page in
                            PageView(page: page, drawing: binding(for: page.number), tool: tools.current, pen: pen, fingerDraws: fingerDraws,
                                     notes: notesByLine, onTapLine: tapLine,
                                     onCircle: { xray($0, on: page) },
                                     onHighlight: { highlight($0, on: page) },
                                     onErase: { erase(at: $0, on: page) },
                                     pendingCircle: xrayCircle?.page == page.number ? xrayCircle?.rect : nil)
                                .scaleEffect(scale, anchor: .topLeading)
                                .frame(width: ScriptPage.size.width * scale, height: ScriptPage.size.height * scale, alignment: .topLeading)
                                .id(page.number)
                        }
                    }
                    .scrollTargetLayout()
                    .frame(minWidth: geo.size.width)
                    .padding(.vertical, 32)
                }
                .scrollPosition(id: $visiblePage, anchor: .top)
                // Two fingers pinch to zoom; the ink is drawn in page coordinates, so it stays on its words.
                .simultaneousGesture(
                    MagnifyGesture()
                        .updating($pinch) { value, state, _ in state = value.magnification }
                        .onEnded { value in zoom = ReaderZoom.clamped(zoom * value.magnification) }
                )
                // Back where the writer left off. A lazy stack only estimates the pages it hasn't drawn, so scroll,
                // let them lay out, and scroll again to land exactly on the page.
                .task {
                    if startPage > 1, pages.contains(where: { $0.number == startPage }) {
                        for _ in 0..<3 {
                            try? await Task.sleep(for: .milliseconds(80))
                            proxy.scrollTo(startPage, anchor: .top)
                        }
                        visiblePage = startPage
                    }
                    resumed = true
                }
                .onChange(of: scrollTarget) { _, page in
                    guard let page else { return }
                    withAnimation { proxy.scrollTo(page, anchor: .top) }
                    scrollTarget = nil
                }
            }
        }
        .background(Theme.desk.ignoresSafeArea())
        .background(PencilDoubleTapReader(onDoubleTap: { tools = PencilTap.after(tools, preference: $0) },
                                          onSqueeze: { point in withAnimation(.snappy) { paletteAt = point ?? .zero } }))
        // Every tool beside the page, where the Pencil can tap it without reaching for the top of the screen.
        .overlay(alignment: .trailing) { toolRail.padding(.trailing, 12) }
        .overlay { paletteOverlay }
        // A light tick as a tool or colour is taken, and a soft success when Claude's answer arrives.
        .sensoryFeedback(.selection, trigger: tools.current)
        .sensoryFeedback(.selection, trigger: pen)
        .sensoryFeedback(.success, trigger: xrayCard?.id) { _, new in new != nil }
        .inspector(isPresented: Binding(get: { xrayCard != nil }, set: { if !$0 { xrayCard = nil } })) {
            if let card = xrayCard {
                XRayCard(model: card,
                         onGo: { scrollTarget = card.page },
                         onEdit: { note in xrayCard = nil; editing = EditingNote(note: note, isNew: false) },
                         onClose: { xrayCard = nil })
                    .inspectorColumnWidth(min: 300, ideal: 340, max: 420)
            }
        }
        .navigationTitle(document.title ?? "Script")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItemGroup(placement: .primaryAction) { viewButtons } }
        .task {
            loadInk()
            notes = noteStore.load(script: inkKey)
        }
        .onChange(of: visiblePage) { _, page in if resumed, let page { onPageChange(page) } }
        .sheet(isPresented: $showingScenes) {
            SceneList(rows: SceneSummary.rows(for: document, notes: notes, inkBounds: ink.mapValues { $0.strokes.map(\.renderBounds) }),
                      breakdown: SceneBreakdown.rows(for: document), scriptTitle: document.title ?? "Script",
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
            VStack(spacing: 10) {
                if let xraying {
                    HStack(spacing: 10) {
                        ProgressView().controlSize(.small)
                        Text("Claude is reading \(xraying)…").font(.subheadline.weight(.medium))
                    }
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .floatingPanel(Capsule())
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.updatesFrequently)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                pageIndicator
            }
            .padding(.bottom, 20)
            .animation(.snappy, value: xraying)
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
        if let existing = notesByLine[line] {
            // An X-ray opens as its card beside the page; any other note opens to edit.
            if let card = XRayCardModel(note: existing, document: document) { xrayCard = card } else { editing = EditingNote(note: existing, isNew: false) }
            return
        }
        guard let note = ScriptNote(on: line, in: document, script: inkKey, color: .yellow) else { return }
        editing = EditingNote(note: note, isNew: true)
    }

    /// A circle with the X-ray tool: keep it on the page, ask Claude about its scene, and open the answer.
    /// Anything that stops it is said out loud, so a circle never just vanishes.
    private func xray(_ rect: CGRect, on page: ScriptPage) {
        let lines = page.lineIndices(fromY: rect.minY, toY: rect.maxY)
        let scene = SceneXRay.scene(around: lines, in: document)
        if let problem = XRayFeedback.problem(circledLines: lines, scene: scene, busyWith: xraying) {
            xrayFailure = problem
            return
        }
        guard let scene else { return }
        xraying = scene.title
        xrayCircle = (page.number, rect)
        Task {
            defer { xraying = nil; xrayCircle = nil }
            do {
                let answer = try await SceneXRay.ask(scene, in: document)
                if let note = SceneXRay.note(answer: answer, for: scene, in: document, script: inkKey, existing: notesByLine[scene.heading]) {
                    saveNote(note)
                    // Show the answer now, beside the page; it also stays in the margin beside the scene heading.
                    xrayCard = XRayCardModel(note: note, document: document)
                }
            } catch {
                xrayFailure = error.localizedDescription
            }
        }
    }

    /// The eraser passing over a highlight lifts it, with undo. Notes with writing are left alone.
    private func erase(at point: CGPoint, on page: ScriptPage) {
        let ids = Set(HighlightErase.erased(at: point, on: page, notes: notes))
        guard !ids.isEmpty else { return }
        let removed = notes.filter { ids.contains($0.id) }
        notes.removeAll { ids.contains($0.id) }
        persistNotes()
        undoManager?.registerUndo(withTarget: UndoBox.shared) { _ in
            for note in removed { saveNote(note) }
        }
        undoManager?.setActionName("Erase highlight")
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

    // MARK: tools

    /// The tool in hand sits on a filled accent disc with a white glyph: a shape change, not only a colour change.
    private func toolButton(_ tool: InkTool) -> some View {
        let on = tools.current == tool
        return Button { withAnimation(.snappy(duration: 0.2)) { tools = tools.choosing(tool) }; paletteAt = nil } label: {
            Image(systemName: tool.systemImage)
                .font(.system(size: 19, weight: on ? .semibold : .regular))
                .frame(width: 44, height: 44)
                .background { if on { Circle().fill(Theme.accent) } }
                .foregroundStyle(on ? Theme.onAccent : Color.primary)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .hoverEffect(.highlight)
        .accessibilityLabel(tool.label)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func colourButton(_ colour: PenColor) -> some View {
        let on = pen == colour && tools.current == .pen
        return Button { pen = colour; tools = tools.choosing(.pen); paletteAt = nil } label: {
            Circle().fill(Color(colour.uiColor))
                .frame(width: on ? 24 : 20, height: on ? 24 : 20)
                .overlay(Circle().strokeBorder(Color.primary.opacity(0.35), lineWidth: 1))
                .overlay(Circle().strokeBorder(on ? Color.primary : .clear, lineWidth: 2).padding(-5))
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(colour.label) pen")
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private var undoButtons: some View {
        Group {
            Button { undoManager?.undo() } label: {
                Image(systemName: "arrow.uturn.backward").font(.system(size: 17)).frame(width: 44, height: 44).contentShape(Circle())
            }
            .accessibilityLabel("Undo")
            Button { undoManager?.redo() } label: {
                Image(systemName: "arrow.uturn.forward").font(.system(size: 17)).frame(width: 44, height: 44).contentShape(Circle())
            }
            .accessibilityLabel("Redo")
        }
        .buttonStyle(.plain)
    }

    /// The rail beside the page: every tool and pen colour, plus undo, one Pencil tap away.
    private var toolRail: some View {
        VStack(spacing: 4) {
            ForEach(PencilPalette.tools) { toolButton($0) }
            Divider().frame(width: 28).padding(.vertical, 4)
            ForEach(PencilPalette.colours) { colourButton($0) }
            Divider().frame(width: 28).padding(.vertical, 4)
            undoButtons
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 6)
        .floatingPanel(Capsule())
    }

    /// The palette a Pencil Pro squeeze opens at the Pencil. Tap a tool to take it, or anywhere else to close.
    @ViewBuilder private var paletteOverlay: some View {
        if let paletteAt {
            GeometryReader { geo in
                let screen = CGRect(origin: .zero, size: geo.size)
                ZStack {
                    Color.black.opacity(0.001).onTapGesture { self.paletteAt = nil }
                    VStack(spacing: 6) {
                        HStack(spacing: 6) { ForEach(PencilPalette.tools) { toolButton($0) } }
                        HStack(spacing: 6) { ForEach(PencilPalette.colours) { colourButton($0) }; undoButtons }
                    }
                    .padding(12)
                    .floatingPanel(RoundedRectangle(cornerRadius: 26, style: .continuous))
                    .position(PencilPalette.centre(near: paletteAt == .zero ? nil : paletteAt, in: screen))
                }
            }
            .accessibilityAddTraits(.isModal)
            .transition(.opacity)
        }
    }

    /// Where the writer is: page and scene, in a quiet pill at the foot of the screen. Tap it for the scene list.
    private var pageIndicator: some View {
        let page = visiblePage ?? pages.first?.number ?? 1
        let firstLine = pages.first { $0.number == page }?.lineIndices.first ?? 0
        let scene = ReaderPosition.scene(page: page, firstLine: firstLine, scenes: document.scenes)
        return Button { showingScenes = true } label: {
            HStack(spacing: 8) {
                Text(ReaderPosition.caption(page: page, pageCount: document.pageCount))
                    .font(.footnote.weight(.semibold).monospacedDigit())
                if let scene {
                    Text(scene.title)
                        .font(ScriptFont.font(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .frame(maxWidth: 260)
                }
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 44)
            .floatingPanel(Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(ReaderPosition.caption(page: page, pageCount: document.pageCount) + (scene.map { ", \($0.title)" } ?? ""))
        .accessibilityHint("Shows every scene")
    }

    /// Buttons about the view, which stay in the toolbar.
    private var viewButtons: some View {
        HStack(spacing: 4) {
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
    /// Where the Pencil hovers, read only by the preview, so hovering never redraws the page or its ink.
    @State private var hover = HoverTracker()
    let fingerDraws: Bool
    let notes: [Int: ScriptNote]
    let onTapLine: (Int) -> Void
    var onCircle: (CGRect) -> Void = { _ in }
    var onHighlight: (CGRect) -> Void = { _ in }
    var onErase: (CGPoint) -> Void = { _ in }
    /// A circle Claude is reading right now, drawn until the answer comes.
    var pendingCircle: CGRect? = nil

    var body: some View {
        ZStack(alignment: .topLeading) {
            Rectangle().fill(Theme.paper)
                .shadow(color: Theme.pageShadow, radius: 1, y: 0)
                .shadow(color: Theme.pageShadow, radius: 14, y: 6)
            Text("\(page.number).")
                .font(ScriptFont.font(size: 12))
                .foregroundStyle(.secondary)
                .position(x: ScriptPage.size.width - 72, y: 42)
                .accessibilityLabel("Page \(page.number)")
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(page.lines.enumerated()), id: \.offset) { row, line in
                    let note = notes[page.lineIndices[row]]
                    Text(line.text.isEmpty ? " " : line.text)
                        .font(ScriptFont.font(size: 12, bold: line.kind == .scene))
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
                      onCircle: onCircle,
                      onSwipe: onHighlight,
                      onErase: onErase,
                      onHover: { [hover] in hover.point = $0 })
                .accessibilityHidden(true)
            if let pendingCircle {
                Ellipse()
                    .stroke(Color.blue, style: StrokeStyle(lineWidth: 3, dash: [8, 5]))
                    .frame(width: pendingCircle.width, height: pendingCircle.height)
                    .offset(x: pendingCircle.minX, y: pendingCircle.minY)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            marginNotes
            HoverLayer(tracker: hover, tool: tool, pen: pen)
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

/// A target for undo registrations that close over view state.
final class UndoBox {
    static let shared = UndoBox()
}
