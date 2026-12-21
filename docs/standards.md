# Standards shared by Shot, Warble and lorcanwashere.com

Shot (`LorcanChinnock/shot`), Warble (`LorcanChinnock/warble`) and the lorcanwashere.com homepage follow the same working rules, so a change in one reads like a change in the others. This page writes them once. Each repo's own AGENTS.md or CLAUDE.md says how to apply them there. Shot's tooling came first and Warble copied it, so when you need a pattern one repo lacks, look in the other.

## Rules all three share

- **An issue comes first.** Every piece of work has a GitHub issue, created before the work starts, as a sub-issue when it belongs to an umbrella issue (for the apps, the release's umbrella).
- **Every pull request links its issue.** `Closes #N` when it finishes the issue, `Part of #N` when it doesn't.
- **Conventional Commit titles for the apps.** Shot and Warble squash-merge, and release-please builds the changelog and version from the title: `fix(scope): …`, `feat(scope): …`, `ci:`, `docs:`, `chore:`. Website changes use `site:`, which release-please ignores. Never edit the version or tags by hand. The homepage has no releases, so its titles are plain.
- **No code comments.** Names explain the code. The reason behind a non-obvious line goes in the area's note under `## Decisions` (`docs/architecture/`), and if there is no note, in the PR. Tool directives (shebangs, `# shellcheck`, `# macOS:`, release-please markers) are exempt. A comment that excused a hack becomes an issue, never a comment.
- **No feature flags.** A change is on as soon as it merges. To undo one, revert its pull request.
- **Docs move in the same PR.** A change that makes the user guide, README, an architecture note or a skill wrong fixes it in that PR. `CHANGELOG.md` is generated, so never edit it.
- **Run the checks before pushing.** `make lint` and `make test`, and push once per PR where you can, so CI confirms rather than debugs.
- **Strings stay in sync.** UI strings go through `Resources/Localizable.xcstrings`. After adding one, run `make strings` and commit the catalog. `make lint` and CI fail while it's stale.
- **Work in a git worktree**, never the main checkout, and remove it with its branch when the PR merges.
- **Never touch the installed app.** `/Applications/Shot.app` and `/Applications/Warble.app` are the copies the user relies on. Dev builds are `ShotDev` and `WarbleDev`, with their own bundle IDs and no update feed.

## Names the two apps share

The same job has the same name in both, so a script written for one reads in the other.

- **Make targets:** `build`, `test`, `lint`, `strings`, `bundle`, `dist`, `notarize`, `dmg`, `run`, `stop`, `e2e`, `test-install`, `test-uninstall`, `icon`, `clean`, and `twins` in Shot.
- **Scripts:** `dev.sh`, `xcodebuild.sh`, `ci-test.sh`, `crash-reports.sh`, `notarize.sh`, `bundle.sh`, `live-check.sh`, `test-install.sh`, `test-uninstall.sh`, `strings.sh`, `make-dev-cert.sh`, `e2e.sh`, `lint.sh`, `dmg.sh`, `smoke.sh`, `comments.py`, `comments-test.py`.
- **Workflows:** `ci.yml` (required checks `linux` and `macos`), `release.yml`, `live-check.yml`, `scorecard.yml`, `claude.yml`, `claude-code-review.yml`, `dependabot-automerge.yml`, plus `.github/dependabot.yml` and `release-please-config.json`.

Run `make twins` in Shot to see which shared files have drifted. It compares them with Warble's copies, with Warble, warble and WARBLE swapped for Shot, shot and SHOT. It prints `same`, `differs (N lines)`, `missing in Warble` or `missing in Shot` for each file, and `make twins V=1` (or `scripts/twins.sh -v`) shows the differences. It is for audits by hand and isn't part of CI or `make lint`. Some differences are right, because the apps differ; the lists below say where.

## Shot only

- The sample apps: MugCo (`make demo`, for QA and screenshots) and ShotDemo (`docs/demo`, for the guide's media).
- The `shot://` links, `shot-dev://` in ShotDev, and `scripts/shotdev-open.sh` to send one.
- `make perf`, which measures the real app with `scripts/perf.sh`. CI can't run it, because it needs Screen Recording.
- Screen Recording permission: `make reset-tcc`, `scripts/ci-allow-screen-recording.sh`, and `e2e.sh` taking real screenshots and recordings.
- ScrollLab (`scripts/scroll-lab`), the scrolling-capture test tool.
- The comment checker is `scripts/comments.py`.

## Warble only

- `WarbleModel`, the Foundation-only target CI builds and tests on Linux, with `Package.swift` and `make test-linux`.
- The mediaremote-adapter submodule, its build phase, and the `adapter` and `adapter-macos-15` jobs that test it.
- VoiceOver CI: `voiceover.yml` and `scripts/voiceover.sh`.
- `warm-cache.yml`, which saves the Linux build cache on main.
- PerfTests, which run in CI on the release PR and on PRs labelled `performance`, and `make perf`.
- `make coverage`, and the `docs/demo` stand-in music player.
- The comment checker is `scripts/comments.sh`.

## lorcanwashere.com

The homepage is a Vite and Cloudflare Worker site with no app, release or strings catalog. It shares the issue, no-comments, no-flags and docs rules above. Its rules are in its own CLAUDE.md and `docs/PRD.md`.
