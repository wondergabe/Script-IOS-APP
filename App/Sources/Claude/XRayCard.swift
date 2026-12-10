import ScriptCore
import SwiftUI

/// What the X-ray card shows: the scene, Claude's answer in its parts, and the note it's saved in.
struct XRayCardModel: Identifiable, Equatable {
    var note: ScriptNote
    var sceneTitle: String
    var page: Int
    var parts: [XRayAnswer.Part]
    var ownWords: String
    var id: String { note.id + "\(note.text.hashValue)" }

    /// Nil for a note with no X-ray in it.
    init?(note: ScriptNote, document: ScriptDocument) {
        guard let answer = XRayAnswer.answer(inNote: note.text) else { return nil }
        self.note = note
        sceneTitle = document.scenes.last { $0.line <= note.start.line }?.title ?? "Opening"
        page = note.page
        parts = XRayAnswer.parts(of: answer)
        ownWords = XRayAnswer.ownWords(inNote: note.text)
    }
}

/// Claude's reading of a scene, beside the page: Wants, Obstacle and Change, each with its own mark.
struct XRayCard: View {
    let model: XRayCardModel
    let onGo: () -> Void
    let onEdit: (ScriptNote) -> Void
    let onClose: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Scene X-ray", systemImage: "sparkle.magnifyingglass")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.accent)
                    Text(model.sceneTitle)
                        .font(ScriptFont.font(size: 17, bold: true))
                        .fixedSize(horizontal: false, vertical: true)
                    Button(action: onGo) {
                        Text("Page \(model.page)").font(.subheadline).frame(minHeight: 44)
                    }
                    .accessibilityHint("Goes to the scene")
                }

                ForEach(Array(model.parts.enumerated()), id: \.offset) { _, part in
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: Self.symbol(for: part.label))
                            .font(.body.weight(.semibold))
                            .foregroundStyle(Theme.accent)
                            .frame(width: 32, height: 32)
                            .background(Theme.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(part.label).font(.caption.weight(.semibold)).textCase(.uppercase).foregroundStyle(.secondary)
                            Text(part.text).font(.body).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }

                if !model.ownWords.isEmpty {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Your note").font(.caption.weight(.semibold)).textCase(.uppercase).foregroundStyle(.secondary)
                        Text(model.ownWords).font(.body)
                    }
                    .accessibilityElement(children: .combine)
                }

                Button { onEdit(model.note) } label: {
                    Label("Edit Note", systemImage: "square.and.pencil").frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.bordered)

                Text("Claude's reading is a note to think with. Circle the scene again for a fresh one.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            .padding(20)
        }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done", action: onClose)
            }
        }
    }

    static func symbol(for label: String) -> String {
        switch label {
        case "Wants": "scope"
        case "Obstacle": "exclamationmark.triangle"
        case "Change": "arrow.triangle.turn.up.right.diamond"
        default: "text.alignleft"
        }
    }
}
