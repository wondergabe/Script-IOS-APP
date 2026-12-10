import SwiftUI

/// Connects Claude with the writer's own Anthropic API key: get a key, paste it, and the app checks it at once.
/// The key goes straight to the Keychain and is never shown again; only its last four characters are.
struct ConnectClaudeView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var entry = ""
    @State private var connection = ClaudeConnection.notConnected
    @State private var message: Message?
    @State private var working = false

    private let keychain = KeychainStore.anthropicKey
    static let consoleKeys = URL(string: "https://console.anthropic.com/settings/keys")!

    struct Message: Equatable {
        var text: String
        var ok: Bool
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(spacing: 12) {
                        Image(systemName: connection.isConnected ? "checkmark.seal.fill" : "sparkles")
                            .font(.system(size: 34, weight: .semibold))
                            .foregroundStyle(Color.accentColor)
                            .frame(width: 72, height: 72)
                            .background(Color.accentColor.opacity(0.12), in: Circle())
                            .accessibilityHidden(true)
                        Text(connection.isConnected ? "Claude is connected" : "Connect Claude")
                            .font(.title2.bold())
                        Text("Circle a scene with the X-ray tool and Claude tells you what each character wants, what's in the way, and what changes.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
                .listRowBackground(Color.clear)

                if case .connected(let masked) = connection {
                    Section {
                        LabeledContent("Key", value: masked)
                        Button { Task { await test() } } label: {
                            HStack {
                                Label("Check Connection", systemImage: "bolt.horizontal")
                                if working { Spacer(); ProgressView() }
                            }
                            .frame(minHeight: 44)
                        }
                        .disabled(working)
                        Button("Disconnect", systemImage: "xmark.circle", role: .destructive) { remove() }
                            .frame(minHeight: 44)
                    } footer: {
                        Text("To use a different key, disconnect and connect again.")
                    }
                } else {
                    Section {
                        step(1, "Create a key in the Claude Console.") {
                            Link(destination: Self.consoleKeys) {
                                Label("Open Claude Console", systemImage: "arrow.up.forward.app")
                                    .frame(minHeight: 44)
                            }
                        }
                        step(2, "Copy the key, then paste it here.") {
                            HStack {
                                SecureField("Anthropic API key", text: $entry)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .textContentType(.password)
                                    .frame(minHeight: 44)
                                    .onSubmit { Task { await connect() } }
                                PasteButton(payloadType: String.self) { strings in
                                    if let first = strings.first { entry = first }
                                }
                                .labelStyle(.iconOnly)
                                .buttonBorderShape(.capsule)
                            }
                        }
                        Button { Task { await connect() } } label: {
                            HStack {
                                Spacer()
                                if working { ProgressView().padding(.trailing, 6) }
                                Text(working ? "Checking…" : "Connect").font(.headline)
                                Spacer()
                            }
                            .frame(minHeight: 44)
                        }
                        .buttonStyle(.borderedProminent)
                        .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                        .disabled(APIKey.normalized(entry) == nil || working)
                    } footer: {
                        Text("Your key stays in this iPad's Keychain. It isn't synced or backed up to other devices, and it's sent only to Anthropic. Claude usage is billed to your Anthropic account.")
                    }
                }

                if let message {
                    Section {
                        Label(message.text, systemImage: message.ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .foregroundStyle(message.ok ? Color.green : Color.orange)
                            .accessibilityAddTraits(.updatesFrequently)
                    }
                }
            }
            .navigationTitle("Claude")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .onAppear(perform: refresh)
        }
    }

    private func step<Content: View>(_ n: Int, _ text: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text("\(n)")
                    .font(.footnote.bold().monospacedDigit())
                    .foregroundStyle(Theme.onAccent)
                    .frame(width: 22, height: 22)
                    .background(Color.accentColor, in: Circle())
                    .accessibilityLabel("Step \(n)")
                Text(text).font(.body)
            }
            content().padding(.leading, 32)
        }
        .padding(.vertical, 4)
    }

    private func refresh() {
        connection = .current(keychain)
    }

    /// Saves the key, then checks it with one tiny request so the writer knows at once whether it works.
    private func connect() async {
        guard let key = APIKey.normalized(entry), !working else { return }
        do {
            try keychain.save(key)
        } catch {
            message = Message(text: "The key couldn't be saved to the Keychain. Try again.", ok: false)
            return
        }
        entry = ""
        refresh()
        await test()
    }

    private func test() async {
        working = true
        defer { working = false }
        do {
            _ = try await ClaudeAPI.ask("Reply with the single word: ready", maxTokens: 10)
            message = Message(text: "Connected. Claude is ready.", ok: true)
        } catch {
            message = Message(text: error.localizedDescription, ok: false)
        }
    }

    private func remove() {
        do {
            try keychain.delete()
            message = Message(text: "Disconnected. The key was removed from this iPad.", ok: true)
        } catch {
            message = Message(text: "The key couldn't be removed. Try again.", ok: false)
        }
        refresh()
    }
}
