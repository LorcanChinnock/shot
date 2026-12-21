---
name: delete-comment
description: Delete code comments from Shot under its no-comments rule, filing an issue for each comment that excused hacky code. Use for /delete-comment, "remove comments", when `make lint` reports comments over the baseline, or to lower `scripts/comments-baseline.txt`.
---

# Delete comments

Shot bans code comments (`scripts/comments.py --check`, run by `make lint`). Code names things well enough to explain itself; the why goes in the PR description and commit. `scripts/comments-baseline.txt` lists files still allowed some comments; it can only go down.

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

1. **Scope.** Work in a worktree under `~/dev/worktrees/`. Pick the paths (the baseline's files, or what the user names). Run `--count` on them.
2. **Hunt excuses before deleting.** An excuse comment props up hacky code: a workaround, timing hack, magic number or raw key code, TODO/for now, duplication, or code that's unreadable once the comment goes. Ordinary rationale is not an excuse.
   - Under ~300 comment lines: read `--list` output and the code yourself.
   - More: fan out Sonnet agents over chunks of ~500 comment lines (only if the user opted into a workflow), each returning `file, line, comment, problem, fix, theme`, with one low-effort skeptic per finding that defaults to "not real".
3. **File issues, lightly.** One umbrella GitHub issue for the session, one sub-issue per theme or file cluster, not per comment. Each sub-issue: the comments (quoted, with `file:line` at the base commit), what's hacky, the fix. Link sub-issues with `gh api repos/{owner}/{repo}/issues/{n}/sub_issues -X POST -F sub_issue_id=<id>` (the id from `gh api repos/{owner}/{repo}/issues/{m} --jq .id`).
4. **Delete.** `scripts/comments.py --strip <paths>`, then `scripts/comments.py --update-baseline`.
5. **Prove only comments went.** Every removed line in `git diff -U0` must be a comment or a line whose trailing comment was trimmed:
   ```bash
   git diff -U0 | grep -E '^-[^-]' | grep -vE '^-\s*$' | grep -vE '^-\s*(//|/\*|\*|#|<!--|\{/\*)'   # must print only lines whose trailing comment was cut
   git diff -U0 | grep -E '^\+[^+]' | grep -vE '^\+\s*$'                                            # each of those lines again, without it
   ```
6. **Verify.** `make lint` and `make test` (prefix `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` if `xcode-select` points at the Command Line Tools). For site files, `cd site && npm run build`.
7. **PR.** `chore: delete comments in <area>`, body `Part of #<umbrella>`, listing the sub-issues filed. Follow `pr-workflow` if it exists.

## When `make lint` flags a new comment

Don't raise the baseline. Rename the symbol, extract a named function or constant, or move the why into the PR description. If a tool needs the comment, it's a directive: add it to `DIRECTIVES`.
