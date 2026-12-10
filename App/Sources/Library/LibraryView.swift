import ScriptCore
import SwiftUI
import UniformTypeIdentifiers

/// Start screen: the writer's scripts, kept between launches, as pages on a desk.
struct LibraryView: View {
    var store = LibraryStore.standard

    @State private var scripts: [OpenedScript] = []
    @State private var loaded = false
    @State private var path: [OpenedScript] = []
    @State private var importing = false
    @State private var showingClaude = false
    @State private var claude = ClaudeConnection.notConnected
    @State private var failure: String?
    @State private var opening: String?
    @State private var saveFailed = false

    private let columns = [GridItem(.adaptive(minimum: 190, maximum: 240), spacing: 28, alignment: .top)]

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                if scripts.isEmpty && loaded {
                    LibraryWelcome(claude: claude, onOpen: { importing = true }, onConnect: { showingClaude = true })
                        .frame(maxWidth: .infinity)
                        .padding(.top, 80)
                } else {
                    LazyVGrid(columns: columns, spacing: 36) {
                        ForEach(scripts) { script in
                            NavigationLink(value: script) { ScriptCard(script: script) }
                                .buttonStyle(.plain)
                                .disabled(script.document == nil)
                                .contextMenu {
                                    Button("Remove from Library", systemImage: "minus.circle", role: .destructive) { remove(script) }
                                }
                        }
                    }
                    .padding(.horizontal, 32)
                    .padding(.vertical, 24)
                }
            }
            .background(Theme.desk.ignoresSafeArea())
            .overlay {
                if let opening {
                    ProgressView("Opening \(opening)…")
                        .padding(24)
                        .floatingPanel(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
            }
            .navigationTitle("Scripty")
            .navigationDestination(for: OpenedScript.self) { script in
                if let document = script.document {
                    ScriptReaderView(document: document, startPage: script.entry.lastPage,
                                     onPageChange: { pageChanged($0, in: script.id) })
                        .onAppear { try? store.markOpened(script.id) }
                        .onDisappear(perform: reorderByOpened)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    ClaudeStatusButton(claude: claude) { showingClaude = true }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button { importing = true } label: { Label("Open a Script", systemImage: "plus") }
                        .frame(minWidth: 44, minHeight: 44)
                }
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: Self.readableTypes) { open($0) }
            .sheet(isPresented: $showingClaude, onDismiss: { claude = .current() }) { ConnectClaudeView() }
            .task { await loadLibrary() }
            .onAppear { claude = .current() }
            .alert("Couldn't open that script", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(failure ?? "") }
            .alert("Couldn't save the library", isPresented: $saveFailed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("The script is open, but it may not be in the library next time. Try opening it again.")
            }
        }
    }

    static let readableTypes: [UTType] = [.plainText, .pdf, .xml]
        + ["fountain", "fdx", "spmd"].compactMap { UTType(filenameExtension: $0) }

    /// Reads every saved script. Each is laid out off the main thread, so a long PDF never holds up the others.
    private func loadLibrary() async {
        guard !loaded else { return }
        let entries = store.load()
        scripts = entries.map { OpenedScript(entry: $0, document: nil) }
        loaded = true
        for entry in entries {
            let store = store
            let document = await Task.detached(priority: .userInitiated) { () -> ScriptDocument? in
                guard let data = try? store.data(for: entry) else { return nil }
                return try? DraftImport.document(from: data, fileName: entry.fileName)
            }.value
            if let i = scripts.firstIndex(where: { $0.id == entry.id }) {
                if let document { scripts[i].document = document } else { scripts.remove(at: i) }
            }
        }
    }

    private func open(_ result: Result<URL, Error>) {
        let url: URL
        let data: Data
        do {
            url = try result.get()
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            data = try Data(contentsOf: url)
        } catch {
            failure = error.localizedDescription
            return
        }
        let fileName = url.lastPathComponent
        opening = fileName
        // Reading a long PDF takes a moment, so it runs off the main thread.
        Task {
            let result = await Task.detached(priority: .userInitiated) {
                Result { try DraftImport.document(from: data, fileName: fileName) }
            }.value
            opening = nil
            switch result {
            case .success(let document):
                // Only a script that reads goes in the library.
                let entry: LibraryStore.Entry
                do {
                    entry = try store.add(fileName: fileName, data: data)
                } catch {
                    saveFailed = true
                    entry = LibraryStore.Entry(id: UUID().uuidString, fileName: fileName, added: 0, opened: 0, lastPage: 1)
                }
                let script = OpenedScript(entry: entry, document: document)
                withAnimation(.snappy) {
                    scripts.removeAll { $0.id == entry.id }
                    scripts.insert(script, at: 0)
                }
                path = [script]
            case .failure(let error):
                failure = error.localizedDescription
            }
        }
    }

    private func pageChanged(_ page: Int, in id: String) {
        try? store.setLastPage(page, for: id)
        if let i = scripts.firstIndex(where: { $0.id == id }) { scripts[i].entry.lastPage = page }
    }

    /// Back in the library, the script just read moves to the front.
    private func reorderByOpened() {
        let order = store.load().map(\.id)
        withAnimation(.snappy) {
            scripts.sort { (order.firstIndex(of: $0.id) ?? .max) < (order.firstIndex(of: $1.id) ?? .max) }
        }
    }

    private func remove(_ script: OpenedScript) {
        try? store.remove(script.id)
        withAnimation { scripts.removeAll { $0.id == script.id } }
    }
}

/// A script in the library: its saved entry, and its laid-out pages once they've been read.
struct OpenedScript: Identifiable, Hashable {
    var entry: LibraryStore.Entry
    var document: ScriptDocument?
    var id: String { entry.id }
    var fileName: String { entry.fileName }

    /// Equal only when nothing shown has changed, so SwiftUI redraws a card once its pages are read or its page moves.
    static func == (a: Self, b: Self) -> Bool { a.entry == b.entry && (a.document == nil) == (b.document == nil) }
    func hash(into h: inout Hasher) { h.combine(id) }
}
