# Contributing to Shot

Thanks for helping. Bug reports, ideas, and pull requests are all welcome. For a large change, open an issue first so we can agree on the approach.

## Design principle

The default is the simplest state. Extra tools, panels and controls start off, and the user turns them on if they want them.

## Set up

You need a Mac with macOS 15 or later and Xcode 16 or later. Shot is an Xcode project, `Shot.xcodeproj`, whose only dependency is the [Sparkle](https://sparkle-project.org) package, for updates.

```bash
git clone https://github.com/LorcanChinnock/shot.git
cd shot
scripts/make-dev-cert.sh   # once: a stable signing identity, so the Screen Recording permission survives rebuilds
make run                   # build and launch ShotDev; make stop quits it
```

Or, better for day-to-day work, open `Shot.xcodeproj` in Xcode and press ⌘R, as described in [Working in Xcode](#working-in-xcode).

macOS ties the Screen Recording permission to the app's code signature. An ad-hoc signature changes on every build, so the permission would reset each time. `make-dev-cert.sh` creates a self-signed certificate named `Shot Dev` in your login keychain, and the build signs with it. Keychain Access shows it as "not trusted"; that's expected and signing still works. To sign with another identity, set `SHOT_SIGN_IDENTITY`.

On the first run, the welcome window asks for the Screen Recording permission. Once you've turned on ShotDev in System Settings › Privacy & Security › Screen & System Audio Recording, click **Relaunch** in the window so the permission takes effect.

Only `make dist` builds `Shot.app` with the update feed. Every other build is `ShotDev.app`: a separate app with its own bundle ID (`dev.lorcan.Shot.dev`), settings, Screen Recording permission and `shot-dev://` URL scheme, and no update feed. It runs beside a released Shot rather than replacing it, and Sparkle never updates it.

Only one ShotDev runs at a time. Xcode's Run and `make run` both go through `scripts/dev.sh`, which first quits every other ShotDev, whether from another worktree, an earlier run or a copy Xcode is debugging. It also quits the installed Shot, since it registers the same global shortcuts, and `make stop` reopens it.

### Make targets

| Target | What it does |
|---|---|
| `make run` | A Debug build, as Xcode's Run makes, launched from `build/DerivedData` after quitting every other ShotDev (`APP_ARGS="-AppleLanguages '(de)'"` passes launch arguments) |
| `make stop` | Quit ShotDev, however it started, and reopen the installed Shot if a run quit it |
| `make build` | A Debug build of the app, the same as Xcode's Build |
| `make test` | Run the unit tests in `Tests/ShotCoreTests` (`ONLY='ShotCoreTests/hitTestFilledKinds()'` runs one) |
| `make lint` | Check for code patterns that have caused bugs (`scripts/lint.sh`) and that the string catalog is up to date |
| `make strings` | Add new strings to `Resources/Localizable.xcstrings` and drop unused ones |
| `make perf-app` | Archive `build/ShotDev.app`, then measure its launch, capture, memory and idle CPU against the budgets |
| `make bundle` | Archive a universal Release `build/ShotDev.app`, as Product › Archive does, and keep the archive with its dSYMs |
| `make dist` | Build a universal (Apple Silicon and Intel) `build/Shot.zip`, as the release workflow does |
| `make icon` | Regenerate the app icon in `Resources/Assets.xcassets` from `scripts/make-icon.swift` |
| `make reset-tcc` | Clear ShotDev's Screen Recording permission |
| `make clean` | Remove build output |

### Working in Xcode

Open `Shot.xcodeproj`. Pick the **Shot** scheme and **My Mac**, then press ⌘R to build ShotDev and run it with the debugger attached, or ⌘U to run the tests in `Tests/Shot.xctestplan`. Breakpoints, the console, SwiftUI previews and `shot-dev://` links all reach the copy Xcode runs. Run `scripts/make-dev-cert.sh` first, as above: the project signs with `Shot Dev`, and the build fails without it.

- **Settings** live in `Config/*.xcconfig`, never in the project file. `Shared.xcconfig` has the version, signing and Swift settings, `Debug.xcconfig` and `Release.xcconfig` the configurations, and each target has its own file. For a setting only you need, such as another signing identity, create `Config/Local.xcconfig`, which git ignores, and set it there: `CODE_SIGN_IDENTITY = Apple Development`, say.
- **New files** need no project edit. The targets use synchronised folders, so a Swift file added under `Sources/Shot`, `Sources/ShotCore` or `Tests/ShotCoreTests` is part of that target.
- **ShotDev or Shot.** Every build is ShotDev, Xcode's included. `Config/Shot.xcconfig` builds Shot, with the update feed, only when `SHOT_DISTRIBUTION=YES`, which only `make dist` passes.
- **Run quits every other ShotDev and the installed Shot** first, through the scheme's pre-action (`scripts/dev.sh prepare`), because the installed Shot registers the same global shortcuts and a hotkey could reach the wrong copy. Stop (⌘.) ends the run; `make stop` then reopens the installed Shot if Run quit it.
- **Languages.** The scheme's Run arguments include `-AppleLanguages (de)`, off. Tick it in Product › Scheme › Edit Scheme › Run › Arguments to try German, and untick it before you commit.
- **ShotCore is optimised in Debug** so the tests stay quick, which makes stepping through it patchy. Set `SWIFT_OPTIMIZATION_LEVEL = -Onone` in `Config/Local.xcconfig` while you debug it.

The Makefile builds the same project through `scripts/xcodebuild.sh`, into `build/DerivedData` rather than Xcode's own folder: Xcode 27 can leave a test bundle unsigned when the IDE and `xcodebuild` share one. CI and the release workflow run the same `make` targets.

## Project layout

```
Sources/ShotCore/     Everything with no window: undo, keyframes, video trim and cuts,
                      hotkeys, layout math, file naming, image encoding, annotations and
                      rendering, redaction, GIF export, segment joining, preferences,
                      the gallery
Sources/Shot/         The app: capture, selection overlay, Quick Access, editor,
                      video editor, recording, gallery, settings, the welcome window,
                      and the design system
Sources/ScrollLab/    The command-line tool behind scripts/scroll-lab
Tests/ShotCoreTests/  ShotCore's Swift Testing suite, and its performance budgets
Tests/Shot.xctestplan The test plan the Shot scheme runs
Resources/            Info.plist, the asset catalog with the app icon, and the string catalogs
Config/               The build settings (.xcconfig files) for every target
Shot.xcodeproj        The project: the Shot, ShotCore, ShotCoreTests and ScrollLab targets
                      and their shared schemes
scripts/              Building, bundling, install, signing certificate, icon, lint,
                      performance checks, and the install and uninstall tests
docs/                 Screenshots for the README and the user guide, and the demo app they show
site/                 The website (see site/README.md)
```

If logic can be tested without a window, a display, or a permission, put it in `ShotCore` and add a test in `Tests/ShotCoreTests`. ShotCore uses Apple's frameworks that need no window (Core Graphics, Core Image, Core Text, ImageIO, AVFoundation and Vision) directly, but imports no AppKit or SwiftUI, and `make lint` checks that. `Shot` holds the AppKit and SwiftUI code that needs a real session.

## Strings and translations

Shot's interface is in English, and every string it shows goes through `Resources/Localizable.xcstrings`, so it can be translated. Each build extracts the strings from `Sources/Shot` and `Sources/ShotCore`. Building in Xcode adds the new ones to the catalog, since the catalog belongs to both targets, and `make strings` does the same from the terminal. `make lint` and CI fail while the catalog is out of date.

A string reaches the catalog when it's a literal passed to an API that localizes:

- SwiftUI's `Text`, `Button`, `Toggle` and the like, and Shot's own `themeTip`, `Tile`, `SettingRow`, `ThemeBadge`, `EmptyState`, `Toast` and other design components. A `String` variable passed to one of these is shown as it is, so a string that needs translating has to be localized where it's defined.
- `String(localized: "…")`, for AppKit titles, alerts, panel messages, ShotCore's labels and errors, and any `String` property that holds text the user reads.

Interpolate values into one string, such as `"Saved \(name)"`, rather than joining fragments, so a translator can reorder the words. Leave `shot://` output, log messages and file names in English.

To add a language, open the catalogs in Xcode, add the language, translate each string and add its code to `CFBundleLocalizations` in `Resources/Info.plist`. `Resources/InfoPlist.xcstrings` holds the camera and microphone permission prompts. To try a language without changing your Mac's, turn on `-AppleLanguages (de)` in the scheme's Run arguments, or run `make run APP_ARGS="-AppleLanguages '(de)'"`.

## Debugging

Shot logs to the unified log under its bundle identifier. File paths are redacted unless you've enabled private data logging.

```bash
log stream --predicate 'subsystem == "dev.lorcan.Shot.dev"'   # ShotDev; a release logs under dev.lorcan.Shot
```

The `shot://` [URL scheme](https://shot.lorcanwashere.com/docs/automation-reference/#url-scheme) drives every action without a keyboard, which helps when you reproduce a bug.

A release's crash report has no symbols, since the app ships stripped. Each release attaches `Shot-<tag>-dSYMs.zip` with the debug symbols for that build. Unzip it and pass the binary's load address from the report to `atos`:

```bash
atos -arch arm64 -o dSYMs/Shot.app.dSYM/Contents/Resources/DWARF/Shot -l <load address> <frame address>
```

## Sending a change

- Keep each pull request focused on one change, and match the style of the surrounding code.
- Run `make lint` and `make test`, then run the app and try your change. CI runs the same checks on macOS, but running them first saves a round trip.
- Use a [Conventional Commits](https://www.conventionalcommits.org) title for the pull request, such as `fix(recording): …` or `feat(editor): …`. Pull requests are squash-merged, so the title becomes the commit on `main`, and release notes are generated from it.
- Use `site: …` for website changes (the Astro site and the user guide in `site/`). release-please ignores that type, so it makes no changelog entry and no new app version. If the same change also alters what the app does, split it, and give the app change its own `fix:` or `feat:` title.

Everyone taking part in the project follows the [Code of Conduct](CODE_OF_CONDUCT.md).

By contributing, you agree that your contributions are licensed under the project's [GPL-3.0 license](LICENSE).

## The redesign branch

The redesign is built on a long-lived `redesign` branch and lands on `main` in one final pull request. Until then:

- Open redesign pull requests against `redesign`. They get the same `linux` and `macos` checks as any pull request, and are squash-merged like the rest.
- Close issues as you go. Put `Closes #N` in each pull request body as usual. GitHub only closes issues for pull requests into `main`, so the Redesign close issues workflow (`.github/workflows/redesign-close-issues.yml`) closes them when the pull request merges into `redesign`. The redesign epic (#1050) is the one issue that stays open: the final `redesign` → `main` pull request closes it.
- Merge `main` into `redesign` by hand when the redesign needs something from it, and before the final pull request, so that one stays small. Resolve any conflicts on the redesign side, so `main` never changes:

  ```bash
  git fetch origin
  git switch -c chore/merge-main-into-redesign origin/redesign
  git merge origin/main      # resolve any conflicts, then commit
  git push -u origin chore/merge-main-into-redesign
  ```

  Then open a pull request into `redesign` titled `chore: merge main into redesign`, so CI checks the merge. Once `linux` and `macos` pass, land it by pushing the merge commit straight onto `redesign`, which fast-forwards the branch and marks the pull request merged:

  ```bash
  git push origin chore/merge-main-into-redesign:redesign
  git push origin --delete chore/merge-main-into-redesign
  ```

  Never squash it: a squash leaves main's commits out of the branch's history, so the next sync conflicts on the same lines again. The merge button can't keep the merge commit either, because the repository only allows squash merges.

An admin can protect `redesign` under Settings › Rules › Rulesets with a branch ruleset that blocks deletion and force pushes. It mustn't require a pull request, or the sync push above is refused.

## Releases

Releases are automated with [release-please](https://github.com/googleapis/release-please). Don't create tags or edit the version by hand.

Before a release, run `make perf-app`, which CI can't run because it needs the Screen Recording permission. It exits non-zero if anything is over budget. See [docs/performance.md](docs/performance.md).

1. When `main` gets a `feat:` or `fix:` commit, release-please opens or updates a release pull request. It bumps the version in `Resources/Info.plist` and `.release-please-manifest.json`, and adds the changes to `CHANGELOG.md`. While Shot is in beta, each release only bumps the beta number, for example `0.7.0-beta.35` to `0.7.0-beta.36`, whether it has features or only fixes. Changes under `site/` never trigger one. Other types such as `docs`, `chore`, `ci`, `refactor`, and `build` appear in the history but don't trigger a release.
2. The release pull request's CI is the release gate: it runs the checks every pull request gets. It runs again on every push to the pull request, and the pull request can't merge until it passes.
   - A repository admin merges the release pull request by hand. The repository has auto-merge turned off.
   - If the gate fails, fix it in a normal pull request first. release-please only updates the release pull request for changes that appear in the changelog, so after a `test:`, `ci:` or `docs:` fix, run `gh pr update-branch <number>` on the release pull request to run the gate again.
3. The merge tags the release (`v0.7.0-beta.36`, say) and creates a draft GitHub release. The release workflow runs the tests again on the tagged commit, since a commit merged after the gate passed may have changed it. At the same time it builds `Shot-<tag>.zip` and signs it for Sparkle. Once both finish, it attaches the zip with `appcast.xml`, the update feed, and only then publishes the release, so the latest release always has a feed. Installed copies read the feed from the latest release. Last, the workflow rebuilds the website. `site/public/install.sh`, the command on the download page, reads the latest release's `SHA256SUMS` and zip, so it needs no change per release. `site/public/uninstall.sh` removes what Shot keeps on a Mac, so add any new folder Shot writes to it and to the Removing Shot guide.

To force a particular version, add a `Release-As: X.Y.Z` line to the body of a commit on `main`.

### Release secrets

The release workflow needs six secrets, which belong in a GitHub Environment named `release` so no other workflow or branch can read them. Create them once, and keep a backup of each somewhere safe: if you lose the Sparkle key, installed copies can't verify updates and you have to ship a new key by hand.

| Secret | What it is |
|---|---|
| `SPARKLE_PRIVATE_KEY` | The EdDSA key that signs updates. Its public half is `SUPublicEDKey` in `Resources/Info.plist`. |
| `DEVELOPER_ID_CERT_P12` | A base64 `.p12` of the Developer ID Application certificate and its private key. Every release signs with it, so macOS keeps the Screen Recording permission across updates. |
| `DEVELOPER_ID_CERT_PASSWORD` | The password for that `.p12`. |
| `NOTARY_API_KEY` | The contents of the App Store Connect API key (`.p8`) that submits each release to Apple's notary service. |
| `NOTARY_KEY_ID` | That key's ID. |
| `NOTARY_ISSUER_ID` | The issuer ID shown above the list of keys. |

Set the environment up once under Settings › Environments › `release`: limit deployment branches and tags to `main` and `v*`, and store the six secrets there instead of at repository level (`gh secret set --env release NAME`). Add a ruleset for `v*` tags that blocks deletion, updates and non-fast-forward pushes. The release build fails if the Developer ID certificate is missing or Apple rejects the app, and prints Apple's log.

release-please opens the release pull request as a GitHub App rather than with the workflow's own token, because GitHub holds the workflows on a pull request from `github-actions[bot]` until someone approves them. Create a private GitHub App once (Settings › Developer settings › GitHub Apps) with no webhook and these repository permissions: Contents, Pull requests and Issues set to read and write. Install it on this repository only. Then store its client ID as a repository variable and a private key as a repository secret. The release-please job runs on every push to `main`, outside the `release` environment, so these two can't live there:

```bash
gh variable set RELEASE_APP_CLIENT_ID                          # paste the app's client ID
gh secret set RELEASE_APP_PRIVATE_KEY < shot-release.private-key.pem
```

Each release also attaches `SHA256SUMS` and a build provenance attestation. To check a direct download, run `shasum -a 256 -c SHA256SUMS` and `gh attestation verify Shot-vX.Y.Z.zip -R LorcanChinnock/shot`.

The certificate and the API key come from an Apple Developer Program membership, and Shot and Warble share them. Create the Developer ID Application certificate in Xcode (Settings › Apple Accounts › Manage Certificates), then export it from Keychain Access as `developer-id.p12`. Create the API key in App Store Connect under Users and Access › Integrations, with the Developer role. Apple lets you download the `.p8` once, so back it up.

```bash
make build                                                     # fetches Sparkle's tools
build/DerivedData/SourcePackages/artifacts/sparkle/Sparkle/bin/generate_keys     # prints the public key for SUPublicEDKey
build/DerivedData/SourcePackages/artifacts/sparkle/Sparkle/bin/generate_keys -x sparkle.key
gh secret set SPARKLE_PRIVATE_KEY < sparkle.key

base64 -i developer-id.p12 | gh secret set --env release DEVELOPER_ID_CERT_P12
gh secret set --env release DEVELOPER_ID_CERT_PASSWORD         # paste the password
gh secret set --env release NOTARY_API_KEY < AuthKey_XXXXXXXXXX.p8
gh secret set --env release NOTARY_KEY_ID                      # paste the key ID
gh secret set --env release NOTARY_ISSUER_ID                   # paste the issuer ID

rm sparkle.key developer-id.p12                                # both stay in your login keychain

```
