# Script Study for iPad: contract

Native iPad version of Script Study, the screenplay study and writing web app (a claude.ai artifact).
This file is the contract: where it disagrees with a plan, the plan has a bug. PLAN.md covers what's next.

## Commands (macOS with Xcode 16+; there is no Mac in the loop today, so CI is where these run)

| What | Command |
|---|---|
| **Gate**: every test, run before each commit | `ci/test.sh` |
| ScriptCore tests | `swift test --package-path Packages/ScriptCore` |
| One ScriptCore test class | `swift test --package-path Packages/ScriptCore --filter AnalysisTests` |
| One ScriptCore test | `swift test --package-path Packages/ScriptCore --filter AnalysisTests/testSearchHonoursLimit` |
| Generate the Xcode project | `xcodegen generate` (install: `brew install xcodegen`) |
| App tests on an iPad simulator | `ci/app-tests.sh` |
| One app test | `xcodebuild test -project ScriptStudy.xcodeproj -scheme ScriptStudy -destination "id=$(ci/ipad-simulator.sh)" -only-testing:ScriptStudyTests/PencilTapTests` |
| Typecheck | Covered by the builds above; Swift has no separate typecheck step |
| Lint / format | None yet. Match the surrounding code |
| CI | `.github/workflows/ci.yml`: runs on push to `main`, on PRs, and manually |
| Swift Playgrounds project | `ci/make-playground.sh` regenerates `ScriptStudy.swiftpm`; commit it. `ci/playground-build.sh` checks it's current and compiles it |
| TestFlight upload (main route) | Open the `.swiftpm` in Swift Playgrounds on iPad › App Settings › Upload to App Store Connect |
| TestFlight upload (CI route) | Actions › TestFlight › Run workflow (`.github/workflows/testflight.yml`) |

`--filter` matches test *names*. Use it to focus while working, never as evidence that a suite passes.

## Layout

- `Packages/ScriptCore`: everything about screenplays that needs no screen. It's a line-for-line port of the web
  app's `SCRIPT` module, and each Swift function names its JavaScript original. **Owns:** `ScriptLine`,
  `ScriptDocument`, `SceneHeading`, `Block`, `ElementType`, `CastMember`, `ReadPart`. Don't redeclare these in the app.
- `App/Sources`: the SwiftUI app. Views stay thin; the logic lives in plain types with tests
  (`PencilTap`, `APIKey`, `KeychainStore`, `ClaudeAPI`, `DraftImport`).
- `App/Tests`: app unit tests. They run in the simulator because the Keychain tests need a real Keychain.
- `ScriptStudy.swiftpm`: the Swift Playgrounds app project, committed so it can be downloaded on the iPad. It's
  generated from the sources above with the manifest in `ci/playground/Package.swift`, and never edited by hand: Playgrounds compiles one module, so ScriptCore's files join the app and `import ScriptCore`
  is dropped. Don't add a second copy of any source.
- `project.yml`: XcodeGen spec. The `.xcodeproj` and `App/Info.plist` are generated and git-ignored.

## Rules for this repo

- **Parity with the web app.** ScriptCore's behaviour matches `SCRIPT` in the web app's index.html. Its golden tests
  hold strings produced by the JavaScript. To change behaviour, change both apps or record the split in PLAN.md.
- **TDD.** Write the failing test, watch it fail in CI for the expected reason, then implement.
- **Secrets.** The Anthropic key is typed by the writer and lives only in the iPad's Keychain
  (`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`). Never put a key in code, tests, fixtures, logs or error text.
  App Store Connect credentials live only in GitHub repository secrets.
- **Claude API.** Version `2026-10-21`; the key goes in `Authorization: Bearer`. Model output is shown as notes and
  never drives a selection or an identifier.
- **Accessibility gate.** Every control has a label. Targets are at least 44 pt. Selection is never shown by colour
  alone (use the `.isSelected` trait and a background). Check light and dark mode.
- **App Store Connect.** No UserDefaults or other "required reason" APIs without adding a privacy manifest first;
  uploads are rejected without one.
- Conventional commits, one task per commit, and no refactor mixed with a behaviour change.

## Project card

- **Customer:** Gabe, writing and studying screenplays on an iPad with Apple Pencil. It's a personal tool today, built
  so it could ship.
- **Trust boundary:** the app talks to Anthropic directly with the writer's own key; there is no server. The Keychain
  is the only place the key exists.
- **Deploy:** TestFlight via the manual workflow. Rollback is to expire the build in App Store Connect.
- **Invariant:** a script reads exactly as the writer wrote it (pages, scenes, cues), and their ink and notes are
  never lost.
- **Riskiest unproven assumption:** that PencilKit pages inside a scrolling SwiftUI reader feel as natural as paper.
  That means Pencil writes, a finger scrolls, and double-tap switches to the eraser. It's unverified until it runs on
  the iPad.
- **Binding constraint:** no Mac. Builds and tests run on GitHub's macOS runners; uploads go from Swift Playgrounds on
  the iPad.
- **Known gaps:** see PLAN.md › Not yet.
