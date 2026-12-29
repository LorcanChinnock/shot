# AGENTS.md

Instructions for any coding agent working in this repository (Claude Code, Codex, Cursor, Copilot and others). Skills, in the open Agent Skills format, live in `.agents/skills/`; Claude Code reads this file directly, and finds the skills through `.claude/skills`, which links there.

Shot is a macOS 15+ menu bar app for screenshots, annotation, screen recording and GIF export. It's an Xcode project, `Shot.xcodeproj` (Swift 6 language mode, strict concurrency), whose only dependency is the Sparkle package. The rules Shot shares with Warble and the lorcanwashere site, and what belongs to Shot alone, are in [docs/standards.md](docs/standards.md).

## Mantra

By default, Shot is fast, convenient and bloat-free for its main use: taking quick, easy screenshots and recordings. If you want more tools, they're built in too, but they stay out of the way until you ask for them.

- Nothing may slow down or clutter the capture → copy/save path.
- The default is the simplest state. Extra tools, panels and controls start off.

## Who uses Shot

Shot is for anyone on a Mac. Design and write for the first person on this list; the later ones opt in to more.

- **The quick sharer.** Takes a screenshot, maybe adds an arrow, and pastes it into a chat or email. Rarely opens Settings. Every default is set for them, and the capture → copy/save path is theirs.
- **The explainer.** Support staff, teachers, managers and testers showing someone what's wrong or how to do something. Annotates, blurs private details, records short walkthroughs with their voice, and exports GIFs.
- **The polisher.** Designers, marketers and writers making images for docs, slides and social posts. Uses the editor: combining screenshots, padding, backgrounds, styled markup, trimmed and sped-up recordings.
- **The AI assistant user.** Asks Claude, ChatGPT or another assistant about what's on their screen. Pastes a marked-up screenshot, or copies its path. Isn't a developer and won't edit a config file or use a terminal.

What this means in practice:
- UI strings, Settings and the user guide speak to everyone. Avoid jargon (JSON, URL scheme) outside the reference pages, and explain it where it can't be avoided.
- When a feature mentions AI, lead with general assistants as examples.
- Technical features, such as the `shot://` links, stay in their own guide pages, so they never clutter the path the quick sharer uses.

## Commands

```bash
make test                         # ShotCoreTests, the unit tests (Swift Testing)
make perf                         # make bundle, then scripts/perf.sh: launch, capture, memory, idle CPU of build/ShotDev.app
make lint                         # scripts/lint.sh, which bans patterns that caused bugs (see below), then a debug build and scripts/strings.sh --check
make strings                      # sync Resources/Localizable.xcstrings with the strings the build extracted
make build                        # Debug build of the app, as Xcode's Build does
make bundle                       # archive a universal Release build/ShotDev.app only
make dmg                          # scripts/dmg.sh: build/Shot.dmg, the drag-to-Applications disk image, from build/Shot.app (after make dist)
make run                          # without Xcode: Debug build, quit other copies, launch (APP_ARGS=… for the app)
make stop                         # quit ShotDev and reopen the installed Shot if a run quit it
scripts/shotdev-open.sh 'shot-dev://gallery'   # send a link to the one running ShotDev
make demo                         # build and open the MugCo sample app (Samples/MugCo): fake data, fixed size, for QA runs and screenshots
cd site && npm run dev            # the marketing site (see site/README.md)
make test ONLY='ShotCoreTests/hitTestFilledKinds()'   # one test or suite
make twins                        # scripts/twins.sh: compare the scripts and workflows Shot shares with Warble's checkout (WARBLE=path, default ~/dev/warble; V=1 shows the diffs). Run by hand in audits, not in CI
make e2e                          # scripts/e2e.sh: run ShotDev and drive core journeys through shot-dev:// links (macOS, needs Screen Recording); APP=build/ShotDev.app tests a built bundle. It refuses `Shot.app` outside GitHub's runners
```

- In Xcode, open `Shot.xcodeproj`: the **Shot** scheme runs and debugs ShotDev (⌘R, which first quits every other ShotDev and the installed Shot) and runs the test plan `Tests/Shot.xctestplan` (⌘U). `make` builds the same project through `scripts/xcodebuild.sh` into `build/DerivedData`, never Xcode's own folder, since Xcode 27 can leave a test bundle unsigned when both build into one.
- Build settings live in `Config/*.xcconfig`, never in the project file: `Shared.xcconfig` (version, signing, Swift), `Debug`/`Release`, and one per target. `Config/Local.xcconfig`, which git ignores, takes personal overrides. Folders are synchronised, so a new Swift file in `Sources/` or `Tests/` needs no project edit.
- Signing uses the `Shot Dev` certificate from `scripts/make-dev-cert.sh` so the Screen Recording permission survives rebuilds. `make reset-tcc` clears it.
- Logs: `log stream --predicate 'subsystem == "com.lorcanwashere.Shot.dev"'` for ShotDev, `com.lorcanwashere.Shot` for a release. Use `Logger.shot("category")` from `Sources/ShotCore/ShotLog.swift`.
- The `shot://` URL scheme drives every action without a keyboard (`shot://annotate?path=`, `shot://edit-video?path=`, `shot://gallery`, `shot://settings?section=`; full list on the URL scheme page, `site/src/guide/10-automation-reference.md`). ShotDev registers `shot-dev://` instead, so it never collides with an installed release.

## Running and testing locally

Run ShotDev through Xcode, with the `run-shotdev` skill (`.agents/skills/run-shotdev/SKILL.md`): it uses the Xcode tools to build, run, read the console, debug and stop. The real installed version is `/Applications/Shot.app`, usually from the curl installer on the website. Never install over, rename or delete `Shot.app`; it is the copy the user relies on.

- **Only one ShotDev runs at a time.** The Shot scheme's Run pre-action, `make run` and `scripts/perf.sh` all call `scripts/dev.sh prepare`, which quits every other ShotDev (another worktree's, an earlier run, one Xcode is debugging) and the installed Shot, whose global shortcuts would otherwise catch hotkeys, and notes that the release was running. Never start ShotDev any other way, such as `open` on a built app.
- **Send links with `scripts/shotdev-open.sh 'shot-dev://pick-color'`,** never a plain `open 'shot-dev://…'`. LaunchServices answers a plain `open` with any ShotDev it has seen, such as a stale build in another checkout's DerivedData, and starts it if it isn't running. The script sends the link to the running copy and stops when none or several are running.
- **Always stop it when finished:** `StopProject`, then `scripts/dev.sh stop` (or `make stop`), which quits anything left and reopens the installed Shot if a run quit it. `scripts/dev.sh status` shows what's running.
- Languages are launch arguments in the scheme, off by default; the Xcode tools can't pass arguments, so use `make run APP_ARGS="-AppleLanguages '(de)'"` for them, then `make stop`.
- Leave ShotDev's settings (`com.lorcanwashere.Shot.dev`) and its Screen Recording permission in place, so the next run doesn't ask for the permission again.

## Capturing something in QA and screenshots

Use the MugCo sample app (`make demo`), not whatever window is open: your screen can show private tabs and mail, and changes every run. It is a fake support inbox in its own package, `Samples/MugCo`, so the main build and CI never compile it. It has an email address and card number to blur, and a wrong balance to point an arrow at. All its data is made up, so captures of it are safe to publish. Its window is titled "Mug Co. Support" and the process is `MugCo`.

To drive ShotDev with computer use, follow the `shot-capture-session` skill first: `request_access` only finds ShotDev while one of its windows is open.

The screenshots and recordings in `docs/media` come from a second sample, `docs/demo` (ShotDemo, "Acme Support"), whose ticket, dashboard and chat scenes are scripted so a reshoot lines up with the last one. Use it to reshoot the guide media (see `docs/demo/README.md`), and MugCo for everything else.

## Architecture

Four targets in `Shot.xcodeproj`, all macOS-only:
- `ShotCore` (`Sources/ShotCore`, a static framework): everything that needs no window, display or permission. It imports no AppKit, SwiftUI or Cocoa (`make lint` checks).
- `Shot` (`Sources/Shot` and `Resources`, the app): AppKit and SwiftUI that need a real session, grouped by feature (`Capture`, `Overlay`, `MenuBar`, `QuickAccess`, `Editor`, `Recording`, `VideoEditor`, `Gallery`, `Settings`, `Design`).
- `ShotCoreTests` (`Tests/ShotCoreTests`) and `ScrollLab` (`Sources/ScrollLab`, the tool behind `scripts/scroll-lab`).

**If logic can be tested without a window, it goes in ShotCore with a test.** The one test target is `Tests/ShotCoreTests`. The app has no tests.

A test earns its place by catching a bug a user would see:
- Assert behaviour and edge cases, never a constant, a default, an enum list or a design table read back from the code. A test that changes with every intended tweak catches nothing.
- For layout, assert invariants (on screen, no overlap, mirrored, a margin from the edge) instead of exact rects built from private insets.
- Put the cases of one rule in one `@Test(arguments:)` table, not one `@Test` per case.
- A test must be able to fail: no `||` that hides the check, no silent `return` when an OS feature is missing (use `.enabled(if:)`), and no comparison that ignores the property in the test's name.
- A test that opens a file saved before a change decodes the old format: a frozen JSON literal, or today's encoding after it checks that the new key is absent. Encoding today's model and decoding it again proves nothing about old files.
- Test a piece of logic in one place. If two types need the same test, the logic belongs in one shared type.
- The test plan runs in English (`Tests/Shot.xctestplan`), so tests may compare localised text with English.

Agents load only this file, so read an area's note before you change that area. Each note holds the detail: what the code decides, which types do it, and the edge cases behind it. Code has no comments, so a note's `## Decisions` section is where the reason for a non-obvious line lives. When you change an area, update its note in the same PR.


| Before changing | Read |
| --- | --- |
| What belongs in ShotCore, or how it handles images and drawing | [core.md](docs/architecture/core.md) |
| Taking a capture: `CaptureCoordinator`, the capture bar, picking what to capture, saving, Quick Access | [capture.md](docs/architecture/capture.md) |
| Annotations, `AnnotationRenderer` or editor undo | [image-editor.md](docs/architecture/image-editor.md) |
| `Recorder`, pausing or audio | [recording.md](docs/architecture/recording.md) |
| The video timeline, or GIF export | [video-editor.md](docs/architecture/video-editor.md) |
| Preferences, `@Setting` or the Settings window | [settings.md](docs/architecture/settings.md) |
| Shared UI components, button kinds, floating panels, motion, lazy lists and grids, or concurrency | [design-system.md](docs/architecture/design-system.md) |
| `site/`, its tokens, or the user guide | [website.md](docs/architecture/website.md) |
| Build, `scripts/`, CI and release workflows, `Config/` or test infrastructure | [tooling.md](docs/architecture/tooling.md) |
| The values the app's design system took from the finished redesign (a record, not a plan) | [redesign/spec.md](docs/redesign/spec.md) |

## Rules enforced by `make lint`

- Use `NSView(hosting:)`, never `NSHostingView(rootView:)`/`NSHostingController`; a plain hosting view crashes when content changes under a visible window. `GlassWindow.swift`, which defines the helper, is exempt.
- Use `@Setting`, never `@AppStorage`; `@AppStorage` updates late, so views show inconsistent state.
- Use `inkBorder(_:width:color:)` rather than `strokeBorder` with any `Theme` colour (a ternary included). It snaps the width to whole device pixels, so 1.5 pt ink is crisp on 1x and Retina. `ThemeStyle.swift`, which defines `inkBorder`, is exempt.
- Use `style: .circular`, never `.continuous`, for rounded corners; continuous corners leave steps under ink borders.
- ShotCore imports no AppKit, SwiftUI or Cocoa, so its logic is tested without a window.
- Use `MonospacedFont.system(ofSize:weight:)`, never `NSFont.monospacedSystemFont`; on macOS 27 the system font crashes text drawing once it has been released and is made again (#1639).
- Never pair `onTapGesture(count: 2)` with a single tap; every single click waits out the double-click interval. Use one `onTapGesture` and read `NSApp.currentEvent?.clickCount`.
- Put a `# macOS: <reason>` comment above each macOS `runs-on` in `.github/workflows/`, saying why the job can't run on Linux, since macOS jobs queue.
- On the site, no card has one thick coloured edge: `border-top-color` and its kin, or a colour on a one-edge border, are rejected (`site/DESIGN.md`).
- No code comments (`scripts/comments.py --check`): name things so the code explains itself, and put the why in the area's note under `## Decisions` (else the PR). `scripts/comments-baseline.txt` only ever goes down; the `delete-comment` skill clears comments, moves each decision they held into its note and files issues for hacky code they excused. Tool directives (shebangs, `# shellcheck`, `# macOS:`, `x-release-please`) are exempt.
- When `shellcheck` is installed, it checks the install and uninstall scripts and their tests.
- When `actionlint` is installed, it checks the workflow files; the `linux` CI job always installs it.

## CI

The repository is public, so GitHub's runners are free, but the free plan runs only 5 macOS jobs at once, so macOS runs can queue (`.github/workflows/ci.yml`):
- Every PR runs two required checks (`ci.yml`). `linux` runs `scripts/lint.sh`. `macos` waits on one `checks` job on a `macos-26` runner, so each PR takes one of the 5 macOS slots, and fails if it fails. When the PR changes only `site/`, `docs/` or top-level Markdown files, `checks` is skipped, which counts as a pass. Its steps run in order:
  - First it checks the code: a debug build, the strings catalog, the ShotCore tests, and `make test-install test-uninstall`.
  - Then the smoke step checks that the app starts. It builds the universal release app as `make dist` does, so the Intel slice must compile. Then `scripts/smoke.sh` launches it and fails if it exits within 8 seconds or leaves a crash report since that launch, which catches a bad entitlement, a missing resource or a Sparkle misconfiguration that no unit test sees.
  - Last, `make e2e` uses that same app: it takes screenshots, opens one in the editor and saves a recording, and fails if a file is missing or ShotDev logs an error. `scripts/ci-allow-screen-recording.sh` grants the permission first, and refuses to run outside GitHub's runners.
  - On the release PR, and on PRs labelled `all-macs` (adding the label alone doesn't start a run), `other-macs` runs `make e2e` with that app on macOS 15, macOS 27 and Intel, and `macos` waits for it too.
  - The tests run through `scripts/ci-test.sh`, which samples the test process when no test has started or ended for five minutes, prints crash reports when the run fails, and keeps the `.xcresult` as an artifact to open in Xcode. `release.yml` builds on the same image.
- The repository has auto-merge turned on only for `dependabot-automerge.yml`, which enables it on Dependabot's patch and minor PRs (not major bumps or Sparkle) so they merge once `linux` and `macos` pass. This is Lorcan's standing approval for those merges, so re-running their failed checks is fine even though a pass merges them. Every other merge needs Lorcan's yes. An admin merges the release PR by hand once the gate has passed. If the gate fails, fix it in a normal PR. release-please updates the release PR only for commits that change the changelog, so after a `test:`, `ci:` or `docs:` fix, run `gh pr update-branch <release PR>` to gate it again.
- `release.yml` runs `make test` on the tagged commit before it signs anything, because a `docs:`, `test:` or `ci:` commit merged after the gate passed can change what's released. Once the app is built, the `use-app` job installs `Shot.app` from the finished disk image and runs `make e2e` on it, with no secrets, and nothing is published unless it passes. The same job then runs `scripts/update-check.sh`, which installs the previous release and updates it to the new one with Sparkle's command-line tool. Releases are signed with the Developer ID certificate and notarized, and so is `Shot.dmg`, the disk image the site's Download button links to (`releases/latest/download/Shot.dmg`). Its window is in `scripts/dmg/`: `settings.py` for dmgbuild, and the background, redrawn with `make-background.swift`. The zip stays for Sparkle and `install.sh`.
- `voiceover.yml`, optional, walks the capture bar, editor and Share menu with real VoiceOver. It runs every Monday on `main`, on PRs labelled `accessibility` and by hand, never on the release PR.
- `captions.yml`, optional, makes captions in ShotDev from a computer voice with pauses between sentences and fails if a sentence has no caption. It runs on PRs that change how captions are made, and by hand.
- `accessibility.yml`, optional, asks for Accessibility in ShotDev over a stale permission, on macOS 26 and 27, through macOS's own prompt. It runs on PRs that change `Permissions.swift`, and by hand.
- `share.yml`, optional, opens AirDrop, Messages, Email and More from the editor's Share menu in ShotDev, on macOS 26 and 27, and sends nothing. It runs on PRs that change `ImageSharer.swift` or `ThemeDropdown.swift`, and by hand.
- After each release, and every Monday, `live-check.yml` installs the app with the live install command, checks that the update file points at a signed update for that version, and runs `make e2e` on the installed app. `scripts/live-check.sh` runs the same checks in a temporary folder on your own Mac, without opening the app. A failure doesn't take the release down: fix it with a new release, or the site if its install script is wrong.
- Run `make lint` and `make test` before every push, and push once per PR where you can, so CI is a check rather than a debugger. Every push re-runs CI, and a newer push cancels the run before it.
- Every release builds and tests again, so let the release-please PR collect several merges rather than releasing after each one.

## Conventions

- UI strings go through `Resources/Localizable.xcstrings` (CONTRIBUTING.md › Strings and translations). Pass literals to localizing APIs: SwiftUI views, the Design components and `Toast`, which take `LocalizedStringResource` with a `@_disfavoredOverload` generic `StringProtocol` overload for text that's already localized. Keep that overload generic: a concrete `String` one, even disfavoured, wins over `LocalizedStringResource` when the call has other arguments, and the literal goes unlocalized. Two traps remain: a literal title next to a `String` subtitle or detail picks the verbatim overload (wrap the title in `String(localized:)`), and a ternary passed to an optional `LocalizedStringResource?` parameter extracts only its first branch (use a computed property), and on Xcode 26 a `switch` returning `LocalizedStringResource?` drops some cases (return `String?` built with `String(localized:)`). Anything else, such as AppKit titles, ShotCore's labels or a `String` property, uses `String(localized:)`. `shot://` output, logs and file names stay English. After adding strings, run `make strings` and commit the catalog; `make lint` and CI fail while it's stale.
- PR titles use Conventional Commits (`feat(editor): …`, `fix(recording): …`). PRs are squash-merged and release-please generates versions and `CHANGELOG.md`, so never edit the version or tags by hand.
- Website changes use the `site:` type, with no scope (`site: remake the guide home`). release-please ignores it, so it makes no changelog entry or app version. `exclude-paths` already skips commits that touch only `site/`, but a PR that also touches app files counts unless it's `site:`. If a change also alters the app's behaviour, split it so the app part has its own `fix:` or `feat:` PR.
- Every PR links an issue or sub-issue: put `Closes #N` (or `Part of #N` when it doesn't finish the issue) in the PR body. Create the issue before starting any work, as a sub-issue when the work belongs to an umbrella issue.
- Any substantial change or new feature must keep docs and marketing in line in the same PR: the user guide in `site/src/guide/`, `README.md`, the landing page `site/src/pages/index.astro`, and the media in `docs/media/` if they now show stale UI. If an update needs new screenshots or recordings you can't make, say so rather than skipping it silently. `CHANGELOG.md` is generated, so don't edit it.
- Only `make dist` builds `Shot.app` with the Sparkle feed. Every other build, Xcode's included, is `ShotDev.app` (bundle ID `com.lorcanwashere.Shot.dev`, executable `ShotDev`, scheme `shot-dev://`, no feed), so dev builds never self-update or replace the installed release. `Config/Shot.xcconfig` switches them on `SHOT_DISTRIBUTION`, which only `make dist` sets.
