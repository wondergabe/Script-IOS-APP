import ScriptCore
import SwiftUI

/// A script in the library, drawn as its title page: brass brads, the title in Courier, and what's inside below.
struct ScriptCard: View {
    let script: OpenedScript

    private var title: String { script.document.title ?? script.fileName }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Theme.paper)
                    .shadow(color: Theme.pageShadow, radius: 10, y: 5)
                VStack(spacing: 10) {
                    Text(title.uppercased())
                        .font(.custom(Theme.font, size: 13).bold())
                        .underline()
                        .multilineTextAlignment(.center)
                        .lineLimit(4)
                    Text(script.fileName).font(.custom(Theme.font, size: 9)).foregroundStyle(.secondary).lineLimit(1)
                }
                .foregroundStyle(.primary)
                .padding(.horizontal, 28)
                VStack {
                    brad
                    Spacer()
                    brad
                }
                .padding(.vertical, 34)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 12)
            }
            .aspectRatio(8.5 / 11, contentMode: .fit)
            .hoverEffect(.lift)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline).lineLimit(2)
                Text(ReaderPosition.summary(pages: script.document.pageCount, scenes: script.document.scenes.count))
                    .font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(ReaderPosition.summary(pages: script.document.pageCount, scenes: script.document.scenes.count))
        .accessibilityHint("Opens the script")
        .accessibilityAddTraits(.isButton)
    }

    private var brad: some View {
        Circle().fill(Theme.brass).frame(width: 9, height: 9).shadow(color: .black.opacity(0.25), radius: 1, y: 1)
    }
}

/// The empty library: what the app is for, and the two things to do first.
struct LibraryWelcome: View {
    let claude: ClaudeConnection
    let onOpen: () -> Void
    let onConnect: () -> Void

    var body: some View {
        VStack(spacing: 28) {
            ScriptyMark().frame(width: 120, height: 120).accessibilityHidden(true)
            VStack(spacing: 10) {
                Text("Read scripts the way you would on paper")
                    .font(.largeTitle.bold())
                    .multilineTextAlignment(.center)
                Text("Open a PDF, Fountain, Final Draft or plain-text script. Write on it with Apple Pencil, highlight lines, and keep notes in the margin.")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 520)
            }
            Button(action: onOpen) {
                Label("Open a Script", systemImage: "doc.badge.plus")
                    .font(.headline)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .buttonBorderShape(.capsule)

            if !claude.isConnected {
                Button(action: onConnect) {
                    HStack(spacing: 14) {
                        Image(systemName: "sparkle.magnifyingglass")
                            .font(.title2)
                            .foregroundStyle(Color.accentColor)
                            .frame(width: 44, height: 44)
                            .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Connect Claude").font(.headline)
                            Text("Circle a scene with the Pencil and Claude reads it for you.")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                    }
                    .padding(14)
                    .frame(maxWidth: 460)
                    .background(.background, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
                }
                .buttonStyle(.plain)
                .padding(.top, 12)
            }
        }
        .padding(.horizontal, 32)
    }
}

/// Toolbar button that shows whether Claude is connected, in words and a symbol, not by colour alone.
struct ClaudeStatusButton: View {
    let claude: ClaudeConnection
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(claude.isConnected ? "Claude" : "Connect Claude",
                  systemImage: claude.isConnected ? "checkmark.seal.fill" : "sparkles")
                .labelStyle(.titleAndIcon)
                .frame(minHeight: 44)
        }
        .accessibilityLabel(claude.isConnected ? "Claude, connected" : "Connect Claude")
    }
}

/// The app's mark, drawn in SwiftUI so it scales and follows dark mode: a script page with a red pencil loop.
struct ScriptyMark: View {
    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width, geo.size.height) / 100
            ZStack {
                RoundedRectangle(cornerRadius: 22 * s, style: .continuous)
                    .fill(LinearGradient(colors: [Color(red: 0.17, green: 0.23, blue: 0.42), Color(red: 0.08, green: 0.11, blue: 0.22)],
                                         startPoint: .top, endPoint: .bottom))
                RoundedRectangle(cornerRadius: 4 * s, style: .continuous)
                    .fill(Color(red: 0.98, green: 0.97, blue: 0.93))
                    .frame(width: 54 * s, height: 70 * s)
                    .overlay(alignment: .topLeading) {
                        VStack(alignment: .leading, spacing: 4 * s) {
                            Capsule().frame(width: 26 * s, height: 3 * s)
                            Capsule().opacity(0.3).frame(width: 34 * s, height: 2 * s)
                            Capsule().opacity(0.3).frame(width: 30 * s, height: 2 * s)
                            Capsule().frame(width: 12 * s, height: 2.5 * s).padding(.leading, 11 * s).padding(.top, 4 * s)
                            Capsule().opacity(0.3).frame(width: 22 * s, height: 2 * s).padding(.leading, 6 * s)
                            Capsule().opacity(0.3).frame(width: 20 * s, height: 2 * s).padding(.leading, 6 * s)
                        }
                        .foregroundStyle(Color(red: 0.12, green: 0.13, blue: 0.2))
                        .padding(.top, 9 * s).padding(.leading, 9 * s)
                    }
                    .overlay {
                        Ellipse()
                            .stroke(Color(red: 0.88, green: 0.25, blue: 0.18), style: StrokeStyle(lineWidth: 2.6 * s, lineCap: .round))
                            .frame(width: 40 * s, height: 22 * s)
                            .rotationEffect(.degrees(-6))
                            .offset(x: 1 * s, y: 4 * s)
                    }
                    .rotationEffect(.degrees(-5))
                    .shadow(color: .black.opacity(0.35), radius: 4 * s, y: 2 * s)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}
