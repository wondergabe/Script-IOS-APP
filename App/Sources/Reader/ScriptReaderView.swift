import PencilKit
import ScriptCore
import SwiftUI

/// A script shown as real pages (US Letter, Courier 12, 54 lines), with a Pencil ink layer on each page.
struct ScriptReaderView: View {
    let document: ScriptDocument
    var inkStore = InkStore.standard

    @Environment(\.scenePhase) private var scenePhase
    @State private var tools = InkToolState.start
    @State private var ink: [Int: PKDrawing] = [:]
    @State private var inkLoaded = false
    @State private var pendingSave: Task<Void, Never>?
    @State private var saveFailed = false
    // In memory on purpose: UserDefaults is a "required reason" API that App Store Connect rejects without a privacy manifest.
    @State private var fingerDraws = false

    private var pages: [ScriptPage] { ScriptPage.split(document.lines) }

    var body: some View {
        GeometryReader { geo in
            let scale = min(1.6, max(0.4, (geo.size.width - 32) / ScriptPage.size.width))
            ScrollView {
                LazyVStack(spacing: 24) {
                    ForEach(pages) { page in
                        PageView(page: page, drawing: binding(for: page.number), tool: tools.current, fingerDraws: fingerDraws)
                            .scaleEffect(scale, anchor: .topLeading)
                            .frame(width: ScriptPage.size.width * scale, height: ScriptPage.size.height * scale, alignment: .topLeading)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
            }
        }
        .background(Color(.secondarySystemBackground))
        .background(PencilDoubleTapReader { tools = PencilTap.after(tools, preference: $0) })
        .navigationTitle(document.title ?? "Script")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItemGroup(placement: .primaryAction) { toolPicker } }
        .task { loadInk() }
        .onDisappear { saveInkNow() }
        .onChange(of: scenePhase) { _, phase in if phase != .active { saveInkNow() } }
        .alert("Couldn't save your ink", isPresented: $saveFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Your marks are still on the page. The app will try again with your next stroke.")
        }
    }

    private var inkKey: String { InkStore.key(for: document) }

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
            Toggle(isOn: $fingerDraws) { Image(systemName: "hand.draw") }
                .toggleStyle(.button)
                .accessibilityLabel("Draw with finger")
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
    var id: Int { number }

    /// Groups lines by the page markers the layout inserted.
    static func split(_ lines: [ScriptLine]) -> [ScriptPage] {
        var pages: [ScriptPage] = []
        for line in lines {
            if line.kind == .page { pages.append(ScriptPage(number: line.page, lines: [])); continue }
            if line.kind == .pageNumber { continue }
            if pages.isEmpty { pages.append(ScriptPage(number: line.page, lines: [])) }
            pages[pages.count - 1].lines.append(line)
        }
        return pages
    }
}

private struct PageView: View {
    let page: ScriptPage
    @Binding var drawing: PKDrawing
    let tool: InkTool
    let fingerDraws: Bool

    var body: some View {
        ZStack(alignment: .topLeading) {
            Rectangle().fill(Color(.systemBackground)).shadow(color: .black.opacity(0.15), radius: 4, y: 1)
            Text("\(page.number).")
                .font(.custom("Courier", size: 12))
                .foregroundStyle(.secondary)
                .position(x: ScriptPage.size.width - 72, y: 42)
                .accessibilityLabel("Page \(page.number)")
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(page.lines.enumerated()), id: \.offset) { _, line in
                    Text(line.text.isEmpty ? " " : line.text)
                        .font(.custom("Courier", size: 12).weight(line.kind == .scene ? .bold : .regular))
                        .frame(height: ScriptPage.lineHeight, alignment: .leading)
                        .fixedSize()
                        .accessibilityHidden(line.kind == .blank)
                }
            }
            .foregroundStyle(Color.primary)
            .offset(x: ScriptPage.margin.x, y: ScriptPage.margin.y)
            InkCanvas(drawing: $drawing, tool: tool, fingerDraws: fingerDraws)
                .accessibilityHidden(true)
        }
        .frame(width: ScriptPage.size.width, height: ScriptPage.size.height)
    }
}
