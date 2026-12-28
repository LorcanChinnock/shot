# ShotCore

Read this before moving logic between ShotCore and the app, or changing how images and drawing are handled. Back to the [architecture index](../../AGENTS.md#architecture).

`Sources/ShotCore` holds everything that needs no window, display or permission: the undo stack, keyframes, cut list and trim range, hotkeys (`ShotAction`, `KeyCombo`), layout math, text wrapping and the sizes of parts of a text (`TextLayout`, `NoteLayout`, `TextRuns`), the annotation model and renderer, the timeline and composition, GIF export, preferences, file naming and the gallery. It imports no AppKit, SwiftUI or Cocoa (`make lint` checks).

The redesign's placement and sizing rules live here too, so they're tested without a window. Examples are where the capture bar and its labels sit (`CaptureBarLayout`, `OverlayBarPlacement`), where the style bar goes (`StyleBarPlacement`), what each editor panel shows (`StylePanelLayout`, `VideoInspectorPanel`) and each `Moment`'s length. The app's view then draws what ShotCore decided.

ShotCore calls Apple's frameworks directly, with no protocol in between:
- Images are `CGImage`s, so a capture keeps its own colour space. `ImageCodec` reads and writes them with ImageIO.
- Drawing takes a `CGContext`. `CGContext+Drawing.swift` adds the bitmap factory, the CTM-mapped `setShadow` and drawing of `CoreTextLine`s.
- Annotation outlines are `CGPath`s, hit-tested by Core Graphics. Filters are `CoreImageEffects`, text is `CoreTextShaper`, OCR is Vision.
- Video goes through `AVVideoReader`, `AVVideoAssembler` and `AVVideoWriter`.

## The earlier bundle ID

Shot was `dev.lorcan.Shot` until its ID became `com.lorcanwashere.Shot` (#1856), and ShotDev likewise. macOS takes the new ID for a new app, so `EarlierBundleID.carryOver` runs first thing in `applicationDidFinishLaunching`, before anything reads a setting or opens a project:

- **Settings are copied once.** A setting already saved under the new ID wins, and `movedFromEarlierBundleID` stops a second copy. The old settings file stays, and `uninstall.sh --everything` removes it.
- **Files in Application Support are moved, not copied.** Projects hold the full paths of kept originals and voiceover takes, so those are rewritten first. Otherwise `ProjectStore.prune` would find no project pointing at an original in the new folder and delete it.
- **A move that stops halfway is safe.** Project files move before the originals and takes they name, so nothing in the new folder is ever without its project, and the next launch carries on. A file that exists in both places stays where it is in each.
- **Permissions and Open at login belong to macOS** and can't be carried over. The welcome window's Screen Recording step shows by itself, because access is missing.
- **Screen Recording needs macOS's prompt helper restarted.** `universalAccessAuthWarn` keeps running for weeks and remembers which ID an app at a path had. After an update that changes the ID, it saved the permission under the old one, so Shot never appeared in System Settings (#1868). `Permissions.requestScreenCapture` quits the helper before it asks, and macOS starts a new one. It does this before every request, not only after the move, because Macs already on 1.1.0 have finished the move. System Settings' privacy pane remembers the old ID in the same way until System Settings is quit, which only matters when someone adds Shot there with **+**.

If logic can be tested without a window, it goes in ShotCore with a test. The one test target is `Tests/ShotCoreTests`, mostly top-level `@Test func`s with sentence-style names. Launch time, memory and idle CPU are measured on the built app by `make perf`, not in the tests.
