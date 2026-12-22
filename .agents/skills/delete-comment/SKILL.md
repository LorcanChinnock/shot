---
name: delete-comment
description: Delete code comments from Shot under its no-comments rule, moving each decision a comment held into its docs/architecture note and filing an issue for each comment that excused hacky code. Use for /delete-comment, "remove comments", when `make lint` reports comments over the baseline, or to lower `scripts/comments-baseline.txt`.
---

# Delete comments

Shot bans code comments (`scripts/comments.py --check`, run by `make lint`). Code names things well enough to explain itself. The why behind non-obvious code lives in the area's note in `docs/architecture/`, under `## Decisions`, because agents read notes but never reopen old PRs. Otherwise it goes in the PR description. `scripts/comments-baseline.txt` lists files still allowed some comments; it can only go down.

`scripts/comments.py` is the one source of truth. Never hand-roll a grep for comments.

If you change `comments.py`, add the case that prompted it to `scripts/comments-cases/` and mark each real comment line `HIT`. `scripts/comments-test.py`, which `make lint` runs, fails if any marked line is missed or any other line is counted.

| Command | Does |
| --- | --- |
| `scripts/comments.py --count [paths]` | comment lines per file, then the total |
| `scripts/comments.py --list [paths]` | every comment line as `file:line: text` |
| `scripts/comments.py --strip [paths]` | deletes them, and blank lines left orphaned |
| `scripts/comments.py --update-baseline` | lowers the baseline to today's counts; refuses to raise it |
| `scripts/comments.py --check` | fails on a file over its baseline, or under it without an update |

Kept on purpose, never counted: shebangs, `# shellcheck`, the `# macOS:` notes CI requires, `// swift-tools-version`, `x-release-please-*`, `@vite-ignore`, `@ts-`/`eslint-` directives, and the `# vX.Y` tag after a SHA-pinned `uses:` (Dependabot reads it). Add a new directive to `DIRECTIVES` in the script only if a tool reads it.

The script never touches text inside strings, so comments in embedded code (Python in a shell heredoc, CSS in a JS template) are neither counted nor stripped: find them with a plain grep and delete them by hand.

## Steps

1. **Scope.** Work in a worktree under `~/dev/worktrees/`, on a `chore/` branch, with a GitHub issue created first. Pick the paths (the baseline's files, or what the user names). Run `--count` on them.
2. **Classify each block of comments.** List with `scripts/comments.py --list <paths>` and group consecutive lines into blocks:
   - **Tautology**: repeats what the names and code already show. Delete.
   - **Stale**: refers to code, files or behaviour that no longer exist or no longer match. Grep to prove it. Delete.
   - **Excuse**: covers a hack that should be fixed in code (a workaround, timing guess, magic number or raw key code, TODO, for now, duplication). A correct workaround for an OS bug is a decision, not an excuse. Delete, then file it (step 4).
   - **Decision record**: a non-obvious why, constraint, edge case or trade-off a future editor would get wrong. Delete, then move it into a note (step 3).
   - Under ~300 comment lines, read the list and the code yourself. More: fan out Sonnet agents over chunks of ~500 lines (only if the user opted into a workflow), each returning `file, line, comment, problem, fix, theme`, with one low-effort skeptic per finding that defaults to "not real".
3. **Move decisions into notes.** Add each one to the `## Decisions` section at the end of the matching note in `docs/architecture/` (the table in AGENTS.md maps areas to notes; build, CI, scripts and `Config/` go in `tooling.md`). Create the section if the note has none. If the note already says it, add nothing. One bullet per decision: `- **Short title.** The why, plainly. (\`path\`, \`Symbol\`)`.
4. **File excuses, lightly.** One umbrella GitHub issue for the session, one sub-issue per theme or file cluster, not per comment. Each sub-issue: the comments (quoted, with `file:line` at the base commit), what's hacky, the fix. Link sub-issues with `gh api repos/{owner}/{repo}/issues/{n}/sub_issues -X POST -F sub_issue_id=<id>` (the id from `gh api repos/{owner}/{repo}/issues/{m} --jq .id`). Never fix the hack in the same PR.
5. **Delete.** `scripts/comments.py --strip <paths>`, then `scripts/comments.py --update-baseline`. If deleting a comment would leave invalid code (an empty `case` or closure body), give it real code such as `break` or `{}`.
6. **Prove only comments went.** Every removed line in `git diff -U0` must be a comment or a line whose trailing comment was trimmed:
   ```bash
   git diff -U0 | grep -E '^-[^-]' | grep -vE '^-\s*$' | grep -vE '^-\s*(//|/\*|\*|#|<!--|\{/\*)'   # must print only lines whose trailing comment was cut
   git diff -U0 | grep -E '^\+[^+]' | grep -vE '^\+\s*$'                                            # each of those lines again, without it
   ```
7. **Verify.** `make lint` and `make test` (prefix `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` if `xcode-select` points at the Command Line Tools). For site files, `cd site && npm run build`.
8. **PR.** `chore: delete comments in <area>`, body `Part of #<umbrella>`, listing the notes updated and the sub-issues filed. Follow `pr-workflow` if it exists.

## When `make lint` flags a new comment

Don't raise the baseline. Rename the symbol, extract a named function or constant, or move the why into the area's note under `## Decisions`. If a tool needs the comment, it's a directive: add it to `DIRECTIVES`.

## Don'ts

- Don't raise a number in the baseline or add a file to it to make lint pass. Delete the comment instead.
- Don't swap a comment for a string literal, an unused variable or a log line that does the same job.
- Don't rename symbols or restructure code in the same PR. If a name needs the comment to make sense, file it as an excuse.
