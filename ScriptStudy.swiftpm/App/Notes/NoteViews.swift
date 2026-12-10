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
                    Text(note.quote).font(.custom("Courier", size: 15))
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
                                Text(note.quote).font(.custom("Courier", size: 15)).lineLimit(3)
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
                            .background(on ? Color.accentColor.opacity(0.2) : Color(.tertiarySystemFill), in: Capsule())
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

/// Every scene, with what the writer has done in it.
struct SceneList: View {
    let rows: [SceneSummary.Row]
    let onGo: (Int) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(rows) { row in
                Button { onGo(row.scene.page); dismiss() } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(row.scene.number == 0 ? "—" : "\(row.scene.number)").font(.headline.monospacedDigit()).frame(minWidth: 28, alignment: .leading)
                            Text(row.scene.title).font(.custom("Courier", size: 15).bold()).lineLimit(2)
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
                    }
                    .frame(minHeight: 44)
                }
                .foregroundStyle(.primary)
                .accessibilityElement(children: .combine)
                .accessibilityHint("Goes to page \(row.scene.page)")
            }
            .navigationTitle("Scenes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }

    @ViewBuilder private func count(_ n: Int, _ symbol: String, _ noun: String) -> some View {
        Label("\(n)", systemImage: symbol)
            .font(.caption.monospacedDigit())
            .foregroundStyle(n == 0 ? Color.secondary.opacity(0.5) : Color.primary)
            .accessibilityLabel("\(n) \(noun)\(n == 1 ? "" : "s")")
    }
}
