# Plan

Why native: an iPad web page can't receive the Apple Pencil double-tap (it's exposed only through
`UIPencilInteraction`), and PencilKit's ink beats anything a canvas element can do. The web app stays the reference
for behaviour. This app catches up to it, then goes past it.

## Phase 0: groundwork (this commit set)

- [x] `ScriptCore` package: Fountain and Final Draft import, page layout, scenes, cast, search, table-read parts,
      Fountain and FDX export, prompt text. Ported from the web app, with its unit tests ported alongside.
- [x] iPad app shell: open a script from Files and read it as real pages (Letter, Courier 12, 54 lines).
- [x] Pencil ink on every page: pen, highlighter, eraser. **Double-tap follows the setting in Settings › Apple Pencil**
      (switch to eraser and back, or switch to the previous tool). Finger scrolls; a toggle lets a finger draw.
- [x] Settings: paste an Anthropic API key, which is saved to the Keychain, can be tested, and can be removed.
- [x] Claude client for API version 2026-10-21, with request building and reply parsing under test.
- [x] CI on macOS runners (both suites, every push). The TestFlight workflow is ready but needs the secrets below.

## TestFlight from the iPad (main route)

1. On the iPad, in Safari: this repo on GitHub › **Code › Download ZIP**. In Files, open Downloads, tap the zip to
   unzip it, then tap `ScriptStudy.swiftpm` inside. It opens in Swift Playgrounds. Tap Run once to check it.
2. App Settings (the sidebar) › enter your Team, bundle ID `com.wondergabe.scriptstudy`, version, and category
   (Productivity) › **Upload to App Store Connect**.
3. In App Store Connect › the app › TestFlight, answer the encryption question when the build appears: the app uses
   only HTTPS ("None of the algorithms mentioned above"). Then add yourself as an internal tester.

## TestFlight from GitHub Actions (alternative, needs a one-time setup)

1. App Store Connect › Apps › **+** › New App: iOS, name "Script Study", bundle ID `com.wondergabe.scriptstudy`
   (register it under Certificates, IDs & Profiles first if it isn't offered), SKU of your choice.
2. App Store Connect › Users and Access › Integrations › **App Store Connect API** › generate a key with
   **App Manager** access. Download the `.p8` (it downloads once). Note the Key ID and Issuer ID.
3. Find your Team ID in the Apple Developer portal under Membership details.
4. GitHub › this repo › Settings › Secrets and variables › Actions › add:
   `APPLE_TEAM_ID`, `ASC_KEY_ID`, `ASC_ISSUER_ID`, and `ASC_KEY_P8` (paste the whole `.p8` file, including the
   BEGIN and END lines).
5. Actions › TestFlight › Run workflow. When it finishes, the build appears in TestFlight after Apple's processing
   (usually 5–30 minutes). Install it on the iPad with the TestFlight app.

The workflow is unverified until the first run with real secrets. Signing is the part most likely to need a fix.

## Phase 1: reach parity for reading (next)

- [x] PDF scripts: `SCRIPT.build` ported to `ScriptCore.build` (golden test from the web app's own output), fed one
      item per word from PDFKit (`PDFText`). Opened from Files like every other format; scans get a clear message.
- [x] Ink persists per script: one file per script in Application Support/Ink, keyed by a hash of the script's text
      (`InkStore`). Split from the web app: its key is `fp`, and the two aren't matched yet; Phase 3's import has to map them.
- [x] Notes persist per script the same way (`NoteStore`). In the reader, turn on Highlight and note, tap a line, pick a
      colour and write. Notes use the web app's annotation fields (`ann`, `s`/`e` as `{l,o}`, `quote`, `note`, `color`).
      Split from the web app: a note covers one whole line, not any text selection.
- [x] Writing on the page: the Pencil always writes (black, red or blue pen, highlighter, eraser, undo and redo). Hold a
      finger on a line to highlight it and type a note; the note is written in the left margin beside the line, and
      notes there never overlap. There is no separate note mode to switch into.
- [x] Scene X-ray: pick the X-ray tool and circle any part of a scene with the Pencil. Claude (with the writer's own
      key) answers Wants / Obstacle / Change, written as a note beside the scene heading. The writer's own words in that
      note stay first; a newer X-ray replaces the older one.
- [x] Snapping highlighter: a rough highlighter swipe becomes a clean highlight of whole words (across lines too), saved
      as a note. Notes take technique tags (suggested ones plus the writer's own), stored as `tags` like the web app.
- [x] Scene list: every scene with its page, length, and counts of Pencil marks, highlights, notes and X-rays.
- [x] Pinch to zoom pages (fit to 4×); ink is in page coordinates so it stays on its words. A button returns to fit.
- [x] After the first iPad test: the eraser lifts highlights it passes over (never a note with writing; undo
      brings it back). Every tool and pen colour sits in a rail beside the page, and a Pencil Pro squeeze opens
      the same palette at the Pencil. An X-ray circle stays on the page, dashed, while Claude reads; the answer
      opens straight away; a circle outside a scene or during another read says why instead of vanishing.
- [x] Design pass: a new app icon (a script page held by brass brads, with a red pencil loop; drawn by
      `design/icon/AppIcon.swift`), the library as title-page cards on a desk, a glass tool rail where the tool in hand
      sits on a filled disc, a page and scene indicator at the foot of the reader, and a Connect Claude screen that
      opens the Claude Console, pastes the key and checks it at once. Signing in with a Claude.ai account isn't
      offered: Anthropic doesn't allow third-party apps to use it, so the writer's own API key stays the way in.
- [x] Premium touches: the library keeps every script between launches (a copy of the file's own bytes in
      Application Support/Library, `LibraryStore`), each card shows page 1 and how far through you are, and a script
      reopens on the page you left. Pages are set in Courier Prime (OFL, bundled as data assets; same 7.2 pt grid as
      Courier). A light haptic marks each tool and colour change. A hovering Pencil previews the tool's mark when
      Settings › Apple Pencil › Show Hover Tool Preview is on (unverified until it runs on a hover-capable iPad).
      A Scene X-ray answer opens as a card in an inspector beside the page, with Wants, Obstacle and Change laid out.
- [x] Scene breakdown: the scene list shows each scene's length in eighths of a page, day or night, and who speaks,
      with totals for pages, day and night scenes, and locations, and exports the breakdown as a .csv. App-only
      (`SceneBreakdown`); the web app has no breakdown yet.
- Scene list, Characters view, and search, using the ScriptCore functions that are already tested.
- Table read with `AVSpeechSynthesizer`: one voice per character, with the narrator for action.

## Phase 2: the writing editor

- Screenplay editor (TextKit 2): element types, Enter and Tab rules, autocomplete for cues and headings, undo.
- Live stats, target length, and Claude scene notes as you write (the web app's DRAFT_MENTOR and SCENE NOTES prompts).
- Export to Fountain, FDX and PDF through the share sheet.

## Phase 3: carry over from the web app

- Import annotations, chat and tags from the web app (export JSON there, import here), then decide whether the two
  apps should sync.

## Not yet (known gaps)

- Ink is keyed by the script's text, so ink made on one draft doesn't follow to an edited draft. The old file stays on
  disk; carrying ink across drafts belongs with the writing editor.
- Scanned PDFs (images, no text) can't be read; that needs OCR (Vision) and isn't planned yet.
- PDFs can be opened only from inside the app (Files picker), not with Files › Share › Open in Script Study.
- Not checked on a device yet: ink saving and reloading on a real iPad, Pencil-only drawing with finger scrolling inside the scaled pages, and double-tap with
  a real Pencil. Both are in the first TestFlight checklist.
- Not seen on screen yet (light or dark): margin notes, the pen colour menu, finger-hold to add a note. Undo and redo use
  the window's undo manager, which PencilKit is expected to share; unverified until it runs.
- Zoom hasn't been seen on screen: ink may look soft at high zoom (PencilKit renders at screen scale before the
  zoom), and the view doesn't yet keep the pinch point still while zooming.
- Scene X-ray hasn't made a real call to Claude yet (tests cover the prompt and the note, not the network). Other
  Claude features (scene notes while writing, Ask) aren't wired into screens yet.
