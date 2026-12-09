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
    @State private var noteMode = false
    @State private var editing: EditingNote?
    @State private var showingNotes = false
    @State private var scrollTarget: Int?
    @State private var notesSaveFailed = false

    private var pages: [ScriptPage] { ScriptPage.split(document.lines) }

    var body: some View {
        GeometryReader { geo in
            let scale = min(1.6, max(0.4, (geo.size.width - 32) / ScriptPage.size.width))
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 24) {
                        ForEach(pages) { page in
                            PageView(page: page, drawing: binding(for: page.number), tool: tools.current, fingerDraws: fingerDraws,
                                     notes: notesByLine, noteMode: noteMode, onTapLine: tapLine)
                                .scaleEffect(scale, anchor: .topLeading)
                                .frame(width: ScriptPage.size.width * scale, height: ScriptPage.size.height * scale, alignment: .topLeading)
                                .id(page.number)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                }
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
        .sheet(item: $editing) { item in
            NoteEditor(note: item.note, isNew: item.isNew, onSave: saveNote, onDelete: { deleteNote(item.note) })
        }
        .sheet(isPresented: $showingNotes) {
            NotesList(notes: notes, onGo: { scrollTarget = $0.page },
                      onEdit: { note in editing = EditingNote(note: note, isNew: false) },
                      onDelete: deleteNote)
        }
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

    private var notesByLine: [Int: ScriptNote] {
        var out: [Int: ScriptNote] = [:]
        for note in notes { out[note.start.line] = note }
        return out
    }

    /// In note mode, a tap on a line opens its note, or starts one.
    private func tapLine(_ line: Int) {
        if let existing = notesByLine[line] { editing = EditingNote(note: existing, isNew: false); return }
        guard let note = ScriptNote(on: line, in: document, script: inkKey, color: .yellow) else { return }
        editing = EditingNote(note: note, isNew: true)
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
            Toggle(isOn: $fingerDraws) { Image(systemName: "hand.draw").frame(minWidth: 44, minHeight: 44) }
                .toggleStyle(.button)
                .accessibilityLabel("Draw with finger")
            Toggle(isOn: $noteMode) { Image(systemName: "highlighter").frame(minWidth: 44, minHeight: 44) }
                .toggleStyle(.button)
                .accessibilityLabel("Highlight and note")
                .accessibilityHint("When on, tap a line to highlight it and write a note. Pencil ink pauses.")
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

private struct PageView: View {
    let page: ScriptPage
    @Binding var drawing: PKDrawing
    let tool: InkTool
    let fingerDraws: Bool
    let notes: [Int: ScriptNote]
    let noteMode: Bool
    let onTapLine: (Int) -> Void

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
                            if let note {
                                // Highlight only the words, not the indentation, as on paper.
                                let indent = CGFloat(line.text.prefix { $0 == " " }.count) * 7.2
                                note.color.swatch.opacity(0.35)
                                    .frame(width: max(0, CGFloat(line.text.count) * 7.2 - indent))
                                    .offset(x: indent)
                            }
                        }
                        .overlay(alignment: .leading) {
                            if let note {
                                // Not by colour alone: a mark in the margin shows the line has a highlight or note.
                                Image(systemName: note.text.isEmpty ? "highlighter" : "text.bubble.fill")
                                    .font(.system(size: 10))
                                    .foregroundStyle(.secondary)
                                    .offset(x: -22)
                            }
                        }
                        .accessibilityHidden(line.kind == .blank)
                        .accessibilityValue(note.map { $0.text.isEmpty ? "Highlighted" : "Note: \($0.text)" } ?? "")
                        .accessibilityAction(named: note == nil ? "Highlight and note" : "Open note") { onTapLine(page.lineIndices[row]) }
                }
            }
            .foregroundStyle(Color.primary)
            .offset(x: ScriptPage.margin.x, y: ScriptPage.margin.y)
            InkCanvas(drawing: $drawing, tool: tool, fingerDraws: fingerDraws)
                .accessibilityHidden(true)
                .allowsHitTesting(!noteMode)
            if noteMode {
                // The whole page is the target: a tap picks the line under it.
                Color.clear
                    .contentShape(Rectangle())
                    .gesture(SpatialTapGesture().onEnded { tap in
                        if let line = page.lineIndex(atY: tap.location.y) { onTapLine(line) }
                    })
                    .accessibilityHidden(true)
            }
        }
        .frame(width: ScriptPage.size.width, height: ScriptPage.size.height)
    }
}

extension ScriptPage {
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
