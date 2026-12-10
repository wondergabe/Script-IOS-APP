import SwiftUI

@main
struct ScriptStudyApp: App {
    init() { ScriptFont.register() }

    var body: some Scene {
        WindowGroup { LibraryView().tint(Theme.accent) }
    }
}
