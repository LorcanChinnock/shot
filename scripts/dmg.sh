#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

app="${1:-build/Shot.app}"
dmg="${2:-build/Shot.dmg}"
name="$(basename "$app" .app)"
[ -d "$app" ] || { echo "error: $app not found; run make dist first" >&2; exit 1; }

venv=build/dmgbuild
python3 -c 'import sys; sys.exit(sys.version_info < (3, 11))' || { echo "error: dmgbuild needs Python 3.11 or later as python3." >&2; exit 1; }
if ! cmp -s scripts/dmg/requirements.txt "$venv/requirements.txt" 2>/dev/null; then
    rm -rf "$venv"
    python3 -m venv "$venv"
    "$venv/bin/pip" install --quiet --disable-pip-version-check --require-hashes -r scripts/dmg/requirements.txt
    cp scripts/dmg/requirements.txt "$venv/requirements.txt"
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
tiffutil -cathidpicheck scripts/dmg/background.png scripts/dmg/background@2x.png -out "$work/background.tiff" > /dev/null

rm -f "$dmg"
"$venv/bin/dmgbuild" -s scripts/dmg/settings.py -D app="$app" -D background="$work/background.tiff" "$name" "$dmg"

if [ -n "${SHOT_SIGN_IDENTITY:-}" ]; then
    codesign --force --sign "$SHOT_SIGN_IDENTITY" --timestamp "$dmg"
    codesign --verify --strict "$dmg"
fi

mount="$work/mount"
hdiutil attach -nobrowse -readonly -mountpoint "$mount" "$dmg" > /dev/null
trap 'hdiutil detach "$mount" -quiet 2>/dev/null || true; rm -rf "$work"' EXIT
[ -d "$mount/$name.app" ] || { echo "error: $dmg has no $name.app" >&2; exit 1; }
[ "$(readlink "$mount/Applications")" = /Applications ] || { echo "error: $dmg has no Applications link" >&2; exit 1; }
codesign --verify --deep --strict "$mount/$name.app"
echo "Wrote $dmg"
