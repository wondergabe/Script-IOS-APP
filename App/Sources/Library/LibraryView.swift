import ScriptCore
import SwiftUI
import UniformTypeIdentifiers

/// Start screen: the scripts the writer has open, as title pages on a desk.
struct LibraryView: View {
    @State private var opened: [OpenedScript] = []
    @State private var importing = false
    @State private var showingClaude = false
    @State private var claude = ClaudeConnection.notConnected
    @State private var failure: String?
    @State private var opening: String?

    private let columns = [GridItem(.adaptive(minimum: 190, maximum: 240), spacing: 28, alignment: .top)]

    var body: some View {
        NavigationStack {
            ScrollView {
                if opened.isEmpty {
                    LibraryWelcome(claude: claude, onOpen: { importing = true }, onConnect: { showingClaude = true })
                        .frame(maxWidth: .infinity)
                        .padding(.top, 80)
                } else {
                    LazyVGrid(columns: columns, spacing: 36) {
                        ForEach(opened) { script in
                            NavigationLink(value: script) { ScriptCard(script: script) }
                                .buttonStyle(.plain)
                                .contextMenu {
                                    Button("Close Script", systemImage: "xmark.circle", role: .destructive) {
                                        withAnimation { opened.removeAll { $0.id == script.id } }
                                    }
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
            .navigationDestination(for: OpenedScript.self) { ScriptReaderView(document: $0.document) }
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
            .onAppear { claude = .current() }
            .alert("Couldn't open that script", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(failure ?? "") }
        }
    }

    static let readableTypes: [UTType] = [.plainText, .pdf, .xml]
        + ["fountain", "fdx", "spmd"].compactMap { UTType(filenameExtension: $0) }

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
                withAnimation(.snappy) { opened.insert(OpenedScript(fileName: fileName, document: document), at: 0) }
            case .failure(let error): failure = error.localizedDescription
            }
        }
    }
}

struct OpenedScript: Identifiable, Hashable {
    let id = UUID()
    let fileName: String
    let document: ScriptDocument

    static func == (a: Self, b: Self) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }
}
