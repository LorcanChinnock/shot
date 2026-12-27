#!/bin/bash
set -euo pipefail

BASE="${SHOT_INSTALL_BASE:-https://github.com/LorcanChinnock/shot/releases/latest/download}"
DEST="${SHOT_INSTALL_DEST:-/Applications}"
OPEN=1

say() { printf '%s\n' "$*"; }
fail() { printf 'Shot was not installed: %s\n' "$*" >&2; exit 1; }

main() {
    for arg in "$@"; do
        case "$arg" in
            --no-open) OPEN=0 ;;
            *) fail "unknown option $arg" ;;
        esac
    done

    [ "$(uname -s)" = "Darwin" ] || fail "Shot only runs on a Mac."
    [ "$(sw_vers -productVersion | cut -d . -f 1)" -ge 15 ] || fail "Shot needs macOS 15 (Sequoia) or later."

    if [ ! -w "$DEST" ]; then
        DEST="$HOME/Applications"
        mkdir -p "$DEST"
        say "/Applications isn't writable by your account, so Shot is going into $DEST."
    fi

    work="$(mktemp -d)"
    trap 'rm -rf "$work"' EXIT

    say "Finding the latest Shot..."
    curl -fsSL "$BASE/SHA256SUMS" -o "$work/SHA256SUMS" || fail "couldn't reach GitHub. Check your connection and try again."
    zip="$(awk '$2 ~ /^Shot-v.*\.zip$/ { print $2; exit }' "$work/SHA256SUMS")"
    [ -n "$zip" ] || fail "the release's checksum list doesn't name a Shot download."

    say "Downloading $zip..."
    curl -fL --progress-bar "$BASE/$zip" -o "$work/$zip" || fail "the download failed. Try again in a minute."

    say "Checking the download..."
    (cd "$work" && grep -F " $zip" SHA256SUMS | shasum -a 256 -c - > /dev/null 2>&1) \
        || fail "the download doesn't match its checksum, so it was thrown away. Try again, and report it at https://github.com/LorcanChinnock/shot/issues if it keeps happening."

    ditto -x -k "$work/$zip" "$work/unpacked"
    [ -d "$work/unpacked/Shot.app" ] || fail "the download didn't contain Shot.app."

    target="$DEST/Shot.app"
    if pgrep -f "$target/Contents/MacOS/" > /dev/null 2>&1; then
        say "Quitting the running Shot..."
        id="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$target/Contents/Info.plist" 2> /dev/null || true)"
        osascript -e "tell application id \"$id\" to quit" > /dev/null 2>&1 || true
        for _ in 1 2 3 4 5 6 7 8 9 10; do
            pgrep -f "$target/Contents/MacOS/" > /dev/null 2>&1 || break
            sleep 0.5
        done
    fi

    if [ -e "$target" ]; then
        mv "$target" "$work/previous.app"
    fi
    if ! ditto "$work/unpacked/Shot.app" "$target"; then
        rm -rf "$target"
        [ -e "$work/previous.app" ] && mv "$work/previous.app" "$target"
        fail "couldn't copy Shot into $DEST. Your previous copy, if you had one, is still there."
    fi
    xattr -dr com.apple.quarantine "$target" 2> /dev/null || true

    say "Installed Shot in $DEST."
    if [ "$OPEN" = 1 ]; then
        open "$target"
        say "Shot is open in your menu bar."
    fi
}

main "$@"
