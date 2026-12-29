# Tooling

Read this before changing the build, `scripts/`, the CI and release workflows, `Config/` or the test infrastructure. Back to the [architecture index](../../AGENTS.md#architecture).

How to run things is in AGENTS.md and CONTRIBUTING.md. This note says what each part is and keeps the reasons. The rules Shot shares with Warble are in [standards.md](../standards.md).

## The build

- `Shot.xcodeproj` has four targets: `ShotCore` (a static framework), `Shot` (the app), `ShotCoreTests` and `ScrollLab`. Folders are synchronised, so a new Swift file in `Sources/` or `Tests/` needs no project edit.
- Build settings live in `Config/*.xcconfig`, never in the project file. `Shared.xcconfig` holds the version, signing and Swift settings. `Debug.xcconfig` and `Release.xcconfig` hold the configuration's own. `Shot.xcconfig`, `ShotCore.xcconfig`, `ShotCoreTests.xcconfig` and `ScrollLab.xcconfig` are one per target. `Config/Local.xcconfig`, which git ignores, takes personal overrides.
- The `make` targets call `scripts/xcodebuild.sh`, which builds into `build/DerivedData` and signs with `SHOT_SIGN_IDENTITY` when set, else the `Shot Dev` certificate from `scripts/make-dev-cert.sh`, else ad hoc with a warning. Afterwards it unregisters every app it built from Launch Services.
- `make bundle` (`scripts/bundle.sh`) archives a universal Release build as `build/ShotDev.app`. With `SHOT_RELEASE=1`, which `make dist` sets, it builds `build/Shot.app` instead, with the Sparkle feed, `-onlyUsePackageVersionsFromResolvedFile` and a required non-ad-hoc signing identity. It sets the build number to the commit count.
- `make dist` zips `Shot.app` and the debug symbols. `make notarize` notarizes the app, rezips it, builds the disk image with `scripts/dmg.sh` and notarizes that too.

## Scripts

| Script | What it does |
| --- | --- |
| `dev.sh` | `prepare`, `run`, `stop` and `status`: keeps one ShotDev running, quitting the installed Shot and reopening it afterwards |
| `shotdev-open.sh` | sends a `shot-dev://` link to the one running ShotDev |
| `xcodebuild.sh`, `bundle.sh` | the build, as above |
| `ci-test.sh` | runs `make test`, samples the test process when nothing starts or ends for five minutes, and copies crash reports on failure |
| `crash-reports.sh` | copies recent crash reports to `$CRASH_REPORT_DIR`, waiting up to `$CRASH_REPORT_WAIT` seconds |
| `lint.sh` | the banned patterns listed in AGENTS.md, then `comments.py --check`, then shellcheck, then actionlint, each when installed |
| `comments.py` | finds, counts and strips comments, and keeps `comments-baseline.txt` |
| `strings.sh` | syncs `Resources/Localizable.xcstrings` with the strings the build extracted; `--check` only compares |
| `e2e.sh` | drives ShotDev through `shot-dev://` links: a screenshot, the editor and a recording; refuses `Shot.app` outside GitHub's runners |
| `smoke.sh` | launches a built app and fails if it exits early or leaves a crash report |
| `perf.sh` | the timed paths and their budgets in [performance.md](../performance.md) |
| `update-check.sh` | updates the previous release to the one being published, from a local copy of the new update file, before anything is published |
| `notarize.sh`, `dmg.sh` | notarization and the disk image |
| `live-check.sh` | installs the live release with the site's install command into a temporary folder and checks the update file, the checksums, the signatures and the notarization tickets, without opening the app |
| `test-install.sh`, `test-uninstall.sh` | test `site/public/install.sh` and `uninstall.sh` against a fake release |
| `demo.sh` | builds and opens the MugCo sample app |
| `make-dev-cert.sh` | makes the `Shot Dev` signing certificate |
| `accessibility-check.sh` | asks for Accessibility in ShotDev over a stale permission and checks it is cleared once and asked for again; refuses to run outside GitHub's runners |
| `captions-check.sh` | makes captions in ShotDev from a computer voice and checks every sentence has one; refuses to run outside GitHub's runners |
| `share-check.sh` | opens each sharing row of the editor's Share menu in ShotDev and checks its window appears with the edited picture, sending nothing; refuses to run outside GitHub's runners |
| `speech-movie.swift` | puts a sound file behind a plain picture as an MP4, for `captions-check.sh` |
| `ci-allow-screen-recording.sh` | grants Screen Recording to a bundle ID; refuses to run outside GitHub's runners |
| `twins.sh` | compares the files Shot shares with Warble's (`make twins`) |

## CI and release

- `ci.yml` runs on every PR. The required checks are `linux` (`scripts/lint.sh`) and `macos`. `macos` waits on `checks` and `other-macs`, and fails if either fails. `checks` is the one macOS job on an ordinary PR. On the release PR, and on PRs labelled `all-macs`, `other-macs` also runs `make e2e` with the app `checks` built on macOS 15, macOS 27 and Intel. `checks` is skipped, which counts as a pass, when the PR changes only `site/`, `docs/` or top-level Markdown files, except `install.sh` and `uninstall.sh`. Its steps run in order: build, strings check, ShotCore tests through `ci-test.sh`, installer tests, the smoke test, then `make e2e` on the app the smoke step built. `linux` installs a pinned actionlint, checked against its published checksum.
- `release.yml` runs release-please. On a release it tests the tagged commit, builds, signs and notarizes the app and the disk image, builds the update feed, checks the finished app with `make e2e` in a job with no secrets, then publishes. The release stays a draft until its assets are attached.
- `live-check.yml` runs `scripts/live-check.sh` after each release and every Monday.
- `voiceover.yml` runs `scripts/voiceover.sh` weekly, on PRs labelled `accessibility` and by hand. It isn't required and the release PR doesn't run it, so no release waits for it. It fails unless VoiceOver reads the named controls it expects in each window, because walking the wrong window once passed. Each walk starts at the window's first item, since VoiceOver opens the editor on the canvas, which is last in its reading order. The editor goes first because the first capture brings up macOS's private window picker prompt, which would cover it. VoiceOver answers "missing value" for a moment while it moves between items, so the script asks again for up to two seconds before it believes it. An item that stays that way counts as unnamed. It then opens the editor's Share menu, presses the down arrow and checks VoiceOver says Messages and Email. AirDrop isn't checked, because VoiceOver reads the first row by itself when the menu opens.
- `captions.yml` runs `scripts/captions-check.sh` on PRs that change how captions are made, and by hand. It isn't required. It grants the permissions and turns on Dictation itself, because GitHub's Macs have it off and macOS then refuses to recognise speech, and it reads the captions from the project ShotDev saves. The voice comes from `say`, so it doesn't show how well captions follow a real person. It needs an Apple silicon runner: on GitHub's Intel Macs, System Events sees none of ShotDev's windows.
- `accessibility.yml` runs `scripts/accessibility-check.sh` on PRs that change `Permissions.swift`, and by hand. It isn't required. It plants a permission that belongs to a differently signed ShotDev, presses Allow… in Settings and then the button in macOS's own prompt. Turning the switch on in System Settings needs the Mac's password, so the script doesn't press it: it turns the permission on in the privacy database instead, then reopens ShotDev and checks Settings says Allowed. macOS doesn't tell a running app about that kind of change, so the check doesn't show the row changing while Settings is open.
- `share.yml` runs `scripts/share-check.sh` on PRs that change `ImageSharer.swift` or `ThemeDropdown.swift`, and by hand. It isn't required. It runs on macOS 26 and 27 because macOS decides which services an app may offer, and once hid three rows from a build that passed every other check. GitHub's Macs have no accounts, Wi-Fi or Bluetooth, so it stops at each service's window: Mail asks for an account, and AirDrop says it's off.
- `scorecard.yml` runs OpenSSF Scorecard weekly. `dependabot-automerge.yml` merges Dependabot's patch and minor bumps once `linux` and `macos` pass. `claude.yml` and `claude-code-review.yml` run Claude on mentions and on each push to a PR.
- Each macOS `runs-on` has a `# macOS: <reason>` line above it, which `make lint` requires, because macOS jobs queue on the free plan.

## Tests

- `Tests/ShotCoreTests` is the one test target, run by the `Shot` scheme through `Tests/Shot.xctestplan`, which runs in English. The app has no tests. What a test must and mustn't do is in AGENTS.md › Architecture.
- `make e2e` and `make perf` cover what unit tests can't: the real app, with Screen Recording.

## Decisions

Code in Shot has no comments, so the reasons behind lines that aren't obvious live here. Each entry names where it applies. Keep an entry in step when you change that code, and delete it when the code goes.

- **`other-macs` runs only on the release PR and PRs labelled `all-macs`.** The free plan runs 5 macOS jobs at once, so ordinary PRs keep to one. (`.github/workflows/ci.yml`)
- **`actionlint.yaml` lists `xcode-27`.** It is GitHub's label for its macOS 27 runner, which actionlint 1.7.12 doesn't know. (`.github/actionlint.yaml`)
- **The app has no `CFBundleName` or `CFBundleDisplayName`.** `Config/Shot.xcconfig` sets the bundle's identity per build: ShotDev for every build but `make dist`, which builds Shot. macOS uses the app's file name. Sparkle, from 2.11, finds the new app in an update by a name in the installed app's `Info.plist` or, with none set, by its bundle ID, so `SUBundleName`, which only Sparkle reads, holds the build's name. Without it, as in 1.0.1, an update with a different bundle ID is refused. Xcode would copy a name from `Info.plist` into `InfoPlist.xcstrings`, where it would override the other build's. (`Resources/Info.plist`, `Config/Shot.xcconfig`)
- **`CFBundleLocalizations` lists the catalogs' languages.** It names the languages `Resources/*.xcstrings` translate into, so macOS shows the app in the first one the user prefers. (`Resources/Info.plist`)
- **`MallocLargeCache` is 0.** Each capture frees several screen-sized buffers, and malloc's large-block cache kept them resident for minutes, about 580 MB after 20 captures. Shot makes few large allocations otherwise, so the cache only costs it (#276). (`Resources/Info.plist`, `LSEnvironment`)
- **`SUFeedURL` is empty in ShotDev.** The updater then never starts, and Sparkle can't replace a local build with a release. (`Resources/Info.plist`, `Config/Shot.xcconfig`, `SHOT_FEED_URL_NO`)
- **Sparkle asks about automatic checks only while the welcome window is closed.** By default it asks at the second launch, and turning on Screen Recording relaunches Shot, so the question landed on top of the welcome window's Shortcuts step (#1902). It now waits for the first launch that doesn't open the welcome window. Until then Shot makes no automatic checks, and Check for Updates… still works. (`Updater.updaterShouldPromptForPermissionToCheck`)
- **The Shot scheme runs `dev.sh prepare` before each run.** Only one ShotDev runs at a time, and the installed release registers the same global shortcuts. `scripts/dev.sh stop` reopens the release. (`Shot.xcodeproj/xcshareddata/xcschemes/Shot.xcscheme`, `scripts/dev.sh`)
- **`dev.sh` never deletes anything in `/Applications`.** A dev script has no business removing an installed app. It used to remove a leftover `ShotDev.app` from an old `make run`. (`scripts/dev.sh`)
- **Builds go in `build/DerivedData`, apart from Xcode's.** Xcode 27 can leave a test bundle unsigned when `make` and Xcode build into one folder. (`scripts/xcodebuild.sh`)
- **The `Shot Dev` certificate keeps the Screen Recording permission.** macOS ties the permission to the app's signature, so an ad hoc signature would ask again after every rebuild. (`scripts/make-dev-cert.sh`, `scripts/xcodebuild.sh`)
- **Built apps are unregistered from Launch Services.** Xcode registers every app it builds, so Spotlight and Open at login could find a build copy instead of the app the user runs. (`scripts/xcodebuild.sh`)
- **`ci-test.sh` samples a stalled test run.** When no test starts or ends for five minutes it prints which tests are running and samples the test process, so a hung run shows where it hung. (`scripts/ci-test.sh`)
- **`e2e.sh` and `ci-allow-screen-recording.sh` refuse to run on a personal Mac.** One drives the app you use, and the other edits the privacy database. They run only on GitHub's throwaway runners. (`scripts/e2e.sh`, `scripts/ci-allow-screen-recording.sh`)
- **`perf` runs outside CI.** CI's runners can't grant Screen Recording, so the budgets are checked by hand before each release. (`scripts/perf.sh`, `docs/performance.md`)
- **`checks` is skipped for site, docs and Markdown-only PRs.** `macos` counts a skipped job as a pass, so those PRs don't queue for one of the five macOS slots the free plan allows. The install scripts count as app files, since the app's tests cover them. (`.github/workflows/ci.yml`, `changes`)
- **The release is tested again at the tag.** A `docs:`, `test:` or `ci:` commit merged after the release PR's checks can change what's released. (`.github/workflows/release.yml`, `test`)
