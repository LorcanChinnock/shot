#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

app="${1:-build/Shot.app}"
dmg="${2:-build/Shot.dmg}"
[ -d "$app" ] || { echo "error: $app not found; run make dist first" >&2; exit 1; }

tools=build/dmgbuild
if [ ! -x "$tools/bin/dmgbuild" ]; then
    python3 -m venv "$tools"
    "$tools/bin/pip" install --quiet --requirement scripts/disk-image/requirements.txt
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
tiffutil -cathidpicheck scripts/disk-image/background.png scripts/disk-image/background@2x.png -out "$work/background.tiff" > /dev/null

rm -f "$dmg"
"$tools/bin/dmgbuild" -s scripts/disk-image/settings.py -D app="$app" -D background="$work/background.tiff" "Shot" "$dmg"

if [ -n "${SHOT_SIGN_IDENTITY:-}" ]; then
    codesign --force --sign "$SHOT_SIGN_IDENTITY" --timestamp "$dmg"
    codesign --verify --strict "$dmg"
fi

mount="$work/mount"
hdiutil attach -nobrowse -readonly -mountpoint "$mount" "$dmg" > /dev/null
trap 'hdiutil detach "$mount" -quiet 2>/dev/null || true; rm -rf "$work"' EXIT
[ -d "$mount/Shot.app" ] || { echo "error: $dmg has no Shot.app" >&2; exit 1; }
[ "$(readlink "$mount/Applications")" = /Applications ] || { echo "error: $dmg has no Applications link" >&2; exit 1; }
codesign --verify --deep --strict "$mount/Shot.app"
echo "Wrote $dmg"
