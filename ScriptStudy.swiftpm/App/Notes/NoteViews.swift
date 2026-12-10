import UniformTypeIdentifiers
import SwiftUI

extension ScriptNote.Color {
    var swatch: Color {
        switch self {
        case .yellow: .yellow
        case .green: .green
        case .pink: .pink
        case .blue: .blue
        }
    }
}

/// Writes or edits the note on a highlighted line.
struct NoteEditor: View {
    @State var note: ScriptNote
    let isNew: Bool
    let onSave: (ScriptNote) -> Void
    let onDelete: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Line") {
                    Text(note.quote).font(ScriptFont.font(size: 15))
                    Text("Page \(note.page)").font(.subheadline).foregroundStyle(.secondary)
                }
                Section("Highlight") {
                    HStack(spacing: 12) {
                        ForEach(ScriptNote.Color.allCases) { color in
                            let selected = note.color == color
                            Button { note.color = color } label: {
                                ZStack {
                                    Circle().fill(color.swatch.opacity(0.6))
                                    if selected { Image(systemName: "checkmark").font(.headline).foregroundStyle(.primary) }
                                }
                                .frame(width: 44, height: 44)
                                .overlay(Circle().strokeBorder(selected ? Color.primary : .clear, lineWidth: 2))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(color.label)
                            .accessibilityAddTraits(selected ? .isSelected : [])
                        }
                    }
                }
                Section("Tags") {
                    TagPicker(tags: $note.tags)
                }
                Section("Note") {
                    TextEditor(text: $note.text)
                        .frame(minHeight: 160)
                        .accessibilityLabel("Note")
                }
                if !isNew {
                    Section {
                        Button("Delete Highlight", role: .destructive) { onDelete(); dismiss() }
                    }
                }
            }
            .navigationTitle(isNew ? "New Note" : "Note")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { onSave(note); dismiss() } }
            }
        }
    }
}

/// Every note in the script, in script order.
struct NotesList: View {
    let notes: [ScriptNote]
    let onGo: (ScriptNote) -> Void
    let onEdit: (ScriptNote) -> Void
    let onDelete: (ScriptNote) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if notes.isEmpty {
                    ContentUnavailableView {
                        Label("No notes yet", systemImage: "text.bubble")
                    } description: {
                        Text("Hold a finger on any line to highlight it and write a note. The note appears in the margin beside it.")
                    }
                }
                ForEach(notes) { note in
                    Button { onGo(note); dismiss() } label: {
                        HStack(alignment: .top, spacing: 12) {
                            RoundedRectangle(cornerRadius: 2).fill(note.color.swatch).frame(width: 6)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(note.quote).font(ScriptFont.font(size: 15)).lineLimit(3)
                                if !note.text.isEmpty { Text(note.text).font(.body).lineLimit(4) }
                                Text("Page \(note.page) · \(note.color.label)").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .frame(minHeight: 44)
                    }
                    .foregroundStyle(.primary)
                    .accessibilityHint("Goes to page \(note.page)")
                    .swipeActions {
                        Button("Delete", role: .destructive) { onDelete(note) }
                        Button("Edit") { dismiss(); onEdit(note) }
                    }
                    .contextMenu {
                        Button("Edit Note") { dismiss(); onEdit(note) }
                        Button("Delete Highlight", role: .destructive) { onDelete(note) }
                    }
                }
            }
            .navigationTitle("Notes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}

/// Technique tags: the common ones one tap away, and any of the writer's own.
struct TagPicker: View {
    @Binding var tags: [String]
    @State private var custom = ""

    var body: some View {
        let all = NoteTags.suggested + tags.filter { tag in !NoteTags.suggested.contains(tag) }
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(all, id: \.self) { tag in
                    let on = tags.contains(tag)
                    Button {
                        if on { tags.removeAll { $0 == tag } } else { tags = NoteTags.adding(tag, to: tags) }
                    } label: {
                        Label(tag, systemImage: on ? "checkmark" : "tag")
                            .font(.subheadline)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 44)
                            .background(on ? Theme.accent.opacity(0.2) : Color(.tertiarySystemFill), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(tag)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
        HStack {
            TextField("Your own tag", text: $custom)
                .onSubmit(addCustom)
                .submitLabel(.done)
            Button("Add", action: addCustom).disabled(custom.trimmingCharacters(in: .whitespaces).isEmpty)
        }
    }

    private func addCustom() {
        tags = NoteTags.adding(custom, to: tags)
        custom = ""
    }
}

/// The breakdown as a .csv file a producer can open in Numbers or Excel.
struct BreakdownFile: Transferable {
    var name: String
    var csv: String
    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { Data($0.csv.utf8) }
            .suggestedFileName { "\($0.name) breakdown.csv" }
    }
}

/// Every scene, with what the writer has done in it and the producer's breakdown.
struct SceneList: View {
    let rows: [SceneSummary.Row]
    /// The producer's breakdown, keyed by the heading's line.
    var breakdown: [SceneBreakdown.Row] = []
    var scriptTitle = "Script"
    let onGo: (Int) -> Void
    @Environment(\.dismiss) private var dismiss

    private var byLine: [Int: SceneBreakdown.Row] { Dictionary(breakdown.map { ($0.scene.line, $0) }, uniquingKeysWith: { a, _ in a }) }

    var body: some View {
        NavigationStack {
            List {
                if !breakdown.isEmpty { Section { totals } }
                Section { ForEach(rows) { row in sceneRow(row) } }
            }
            .navigationTitle("Scenes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
                if !breakdown.isEmpty {
                    ToolbarItem(placement: .topBarLeading) {
                        ShareLink(item: BreakdownFile(name: scriptTitle, csv: SceneBreakdown.csv(breakdown)),
                                  preview: SharePreview("\(scriptTitle) breakdown")) {
                            Label("Export Breakdown", systemImage: "square.and.arrow.up")
                        }
                        .accessibilityHint("Shares a spreadsheet of every scene's length, setting, time and cast")
                    }
                }
            }
        }
    }

    private var totals: some View {
        let day = breakdown.filter { $0.heading.light == .day }.count
        let night = breakdown.filter { $0.heading.light == .night }.count
        let locations = Set(breakdown.map { $0.heading.location.uppercased() }).count
        return HStack(spacing: 22) {
            stat(SceneBreakdown.totalLength(breakdown), "pages")
            stat("\(day)", "day")
            stat("\(night)", "night")
            stat("\(locations)", locations == 1 ? "location" : "locations")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.title3.weight(.semibold).monospacedDigit())
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private func breakdownLine(_ b: SceneBreakdown.Row) -> some View {
        HStack(spacing: 10) {
            Text(SceneBreakdown.pageLength(b.eighths) + " pg").font(.caption.monospacedDigit().weight(.medium))
            switch b.heading.light {
            case .day: Label(b.heading.time, systemImage: "sun.max").font(.caption)
            case .night: Label(b.heading.time, systemImage: "moon").font(.caption)
            case .unknown: if !b.heading.time.isEmpty { Text(b.heading.time).font(.caption) }
            }
            if !b.cast.isEmpty {
                Label(b.cast.map { $0.capitalized }.joined(separator: ", "), systemImage: "person.2")
                    .font(.caption).lineLimit(1)
            }
        }
        .foregroundStyle(.secondary)
        .padding(.leading, 36)
    }

    @ViewBuilder private func sceneRow(_ row: SceneSummary.Row) -> some View {
                Button { onGo(row.scene.page); dismiss() } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(row.scene.number == 0 ? "—" : "\(row.scene.number)").font(.headline.monospacedDigit()).frame(minWidth: 28, alignment: .leading)
                            Text(row.scene.title).font(ScriptFont.font(size: 15, bold: true)).lineLimit(2)
                            Spacer()
                            Text("p. \(row.scene.page)").font(.caption).foregroundStyle(.secondary)
                        }
                        HStack(spacing: 14) {
                            count(row.marks, "pencil.tip", "mark")
                            count(row.highlights, "highlighter", "highlight")
                            count(row.notes, "text.bubble", "note")
                            count(row.xrays, "sparkle.magnifyingglass", "X-ray")
                            if row.pages > 1 { Text("\(row.pages) pages").font(.caption).foregroundStyle(.secondary) }
                        }
                        .padding(.leading, 36)
                        if let b = byLine[row.scene.line] { breakdownLine(b) }
                    }
                    .frame(minHeight: 44)
                }
                .foregroundStyle(.primary)
                .accessibilityElement(children: .combine)
                .accessibilityHint("Goes to page \(row.scene.page)")
    }

    @ViewBuilder private func count(_ n: Int, _ symbol: String, _ noun: String) -> some View {
        Label("\(n)", systemImage: symbol)
            .font(.caption.monospacedDigit())
            .foregroundStyle(n == 0 ? Color.secondary.opacity(0.5) : Color.primary)
            .accessibilityLabel("\(n) \(noun)\(n == 1 ? "" : "s")")
    }
}
