import SwiftUI

/// Where the writer adds their own Anthropic API key. The key goes straight to the Keychain and is never shown again.
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var entry = ""
    @State private var savedMask: String?
    @State private var message: String?
    @State private var testing = false

    private let keychain = KeychainStore.anthropicKey

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if let savedMask {
                        LabeledContent("Saved key", value: savedMask)
                        Button("Test the Key") { Task { await test() } }.disabled(testing)
                        Button("Remove Key", role: .destructive) { remove() }
                    }
                    SecureField(savedMask == nil ? "Paste your Anthropic API key" : "Paste a new key to replace it", text: $entry)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .textContentType(.password)
                    Button("Save Key") { save() }.disabled(APIKey.normalized(entry) == nil)
                } header: {
                    Text("Claude")
                } footer: {
                    Text("Create a key in the Claude Console. It's stored in this iPad's Keychain, isn't synced or backed up to other devices, and is sent only to Anthropic.")
                }
                if let message {
                    Section { Text(message).accessibilityAddTraits(.updatesFrequently) }
                }
            }
            .navigationTitle("Settings")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .onAppear(perform: refresh)
        }
    }

    private func refresh() {
        let saved: String? = (try? keychain.read()) ?? nil
        savedMask = saved.map(APIKey.masked)
    }

    private func save() {
        guard let key = APIKey.normalized(entry) else { return }
        do {
            try keychain.save(key)
            entry = ""
            message = "Key saved."
        } catch {
            message = "The key couldn't be saved to the Keychain. Try again."
        }
        refresh()
    }

    private func remove() {
        do { try keychain.delete(); message = "Key removed." } catch { message = "The key couldn't be removed. Try again." }
        refresh()
    }

    private func test() async {
        testing = true
        defer { testing = false }
        do {
            _ = try await ClaudeAPI.ask("Reply with the single word: ready", maxTokens: 10)
            message = "The key works."
        } catch {
            message = error.localizedDescription
        }
    }
}
