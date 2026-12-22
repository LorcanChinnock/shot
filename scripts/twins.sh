#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

warble="${WARBLE:-$HOME/dev/warble}"
verbose=0
[ "${1:-}" = "-v" ] && verbose=1
[ -d "$warble" ] || { echo "error: no Warble checkout at $warble; set WARBLE to its path." >&2; exit 1; }

files=(
    scripts/dev.sh scripts/xcodebuild.sh scripts/ci-test.sh scripts/crash-reports.sh
    scripts/notarize.sh scripts/bundle.sh scripts/update-check.sh scripts/live-check.sh scripts/test-install.sh
    scripts/test-uninstall.sh scripts/strings.sh scripts/make-dev-cert.sh scripts/e2e.sh
    scripts/lint.sh scripts/smoke.sh scripts/comments.py scripts/comments-test.py scripts/dmg.sh
    .github/workflows/ci.yml .github/workflows/release.yml .github/workflows/live-check.yml
    .github/workflows/scorecard.yml .github/workflows/claude.yml
    .github/workflows/claude-code-review.yml .github/workflows/dependabot-automerge.yml
    .github/dependabot.yml release-please-config.json
)

swapped="$(mktemp)"
trap 'rm -f "$swapped"' EXIT

for file in "${files[@]}"; do
    if [ ! -f "$warble/$file" ]; then
        printf '%-48s missing in Warble\n' "$file"
        continue
    fi
    if [ ! -f "$file" ]; then
        printf '%-48s missing in Shot\n' "$file"
        continue
    fi
    sed -e 's/Warble/Shot/g' -e 's/warble/shot/g' -e 's/WARBLE/SHOT/g' "$warble/$file" > "$swapped"
    changed="$(diff "$file" "$swapped" | grep -c '^[<>]' || true)"
    if [ "$changed" = 0 ]; then
        printf '%-48s same\n' "$file"
    else
        printf '%-48s differs (%s lines)\n' "$file" "$changed"
        if [ "$verbose" = 1 ]; then
            diff -u --label "Shot $file" --label "Warble $file" "$file" "$swapped" || true
            echo
        fi
    fi
done
