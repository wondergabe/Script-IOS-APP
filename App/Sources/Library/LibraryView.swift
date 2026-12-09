import ScriptCore
import SwiftUI
import UniformTypeIdentifiers

/// Start screen: open a draft from Files.
struct LibraryView: View {
    @State private var opened: [OpenedScript] = []
    @State private var importing = false
    @State private var showingSettings = false
    @State private var failure: String?
    @State private var opening: String?

    var body: some View {
        NavigationStack {
            List {
                if opened.isEmpty {
                    ContentUnavailableView {
                        Label("No scripts open", systemImage: "doc.text")
                    } description: {
                        Text("Open a PDF, Fountain, Final Draft or plain-text script from Files.")
                    } actions: {
                        Button("Open a Script") { importing = true }.buttonStyle(.borderedProminent)
                    }
                }
                ForEach(opened) { script in
                    NavigationLink(value: script) {
                        VStack(alignment: .leading) {
                            Text(script.document.title ?? script.fileName).font(.headline)
                            Text("\(script.document.pageCount) pages · \(script.document.scenes.count) scenes")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .overlay {
                if let opening {
                    ProgressView("Opening \(opening)…")
                        .padding(24)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
                }
            }
            .navigationTitle("Script Study")
            .navigationDestination(for: OpenedScript.self) { ScriptReaderView(document: $0.document) }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { importing = true } label: { Label("Open a Script", systemImage: "plus") }
                }
                ToolbarItem(placement: .topBarLeading) {
                    Button { showingSettings = true } label: { Label("Settings", systemImage: "gearshape") }
                }
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: Self.readableTypes) { open($0) }
            .sheet(isPresented: $showingSettings) { SettingsView() }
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
            case .success(let document): opened.insert(OpenedScript(fileName: fileName, document: document), at: 0)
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
