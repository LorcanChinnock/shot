#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

script="$PWD/site/public/install.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

if command -v shellcheck > /dev/null; then
    shellcheck "$script"
else
    echo "shellcheck isn't installed; skipping it."
fi

release="$work/release"
dest="$work/Applications"
mkdir -p "$release" "$dest" "$work/app/Shot.app/Contents/MacOS"
echo "new" > "$work/app/Shot.app/Contents/MacOS/Shot"
ditto -c -k --keepParent "$work/app/Shot.app" "$release/Shot-v9.9.9.zip"
(cd "$release" && shasum -a 256 Shot-v9.9.9.zip > SHA256SUMS)

run() { SHOT_INSTALL_BASE="file://$release" SHOT_INSTALL_DEST="$dest" "$script" --no-open; }

run > /dev/null
[ "$(cat "$dest/Shot.app/Contents/MacOS/Shot")" = "new" ] || { echo "FAIL: Shot.app wasn't installed"; exit 1; }
if grep -q com.apple.quarantine <<< "$(xattr -lr "$dest/Shot.app")"; then echo "FAIL: the installed app is quarantined"; exit 1; fi

echo "stale" > "$dest/Shot.app/Contents/stale.txt"
run > /dev/null
[ ! -e "$dest/Shot.app/Contents/stale.txt" ] || { echo "FAIL: a file from the old copy survived"; exit 1; }

echo "tampered" > "$work/app/Shot.app/Contents/MacOS/Shot"
rm "$release/Shot-v9.9.9.zip"
ditto -c -k --keepParent "$work/app/Shot.app" "$release/Shot-v9.9.9.zip"
if run > "$work/out.txt" 2>&1; then echo "FAIL: a tampered download was installed"; exit 1; fi
grep -q "checksum" "$work/out.txt" || { echo "FAIL: no checksum message"; cat "$work/out.txt"; exit 1; }
[ "$(cat "$dest/Shot.app/Contents/MacOS/Shot")" = "new" ] || { echo "FAIL: the good copy was overwritten"; exit 1; }

echo "install.sh: all checks passed"
