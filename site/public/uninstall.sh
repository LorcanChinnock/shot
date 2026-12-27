#!/bin/bash
set -euo pipefail

EVERYTHING=0
HOME_DIR="${SHOT_UNINSTALL_HOME:-$HOME}"
TESTING=0
[ -n "${SHOT_UNINSTALL_HOME:-}" ] && TESTING=1
ID="com.lorcanwashere.Shot"
EARLIER_ID="dev.lorcan.Shot"

say() { printf '%s\n' "$*"; }
fail() { printf 'Shot was not removed: %s\n' "$*" >&2; exit 1; }

find_app() {
    local dir
    for dir in "${SHOT_UNINSTALL_APPS:-/Applications}" "$HOME_DIR/Applications"; do
        if [ -d "$dir/Shot.app" ]; then
            printf '%s\n' "$dir/Shot.app"
            return 0
        fi
    done
    return 1
}

main() {
    for arg in "$@"; do
        case "$arg" in
            --everything) EVERYTHING=1 ;;
            *) fail "unknown option $arg" ;;
        esac
    done
    [ "$(uname -s)" = "Darwin" ] || fail "Shot only runs on a Mac."

    app=""
    app="$(find_app)" || true

    if [ -n "$app" ] && [ "$TESTING" = 0 ] && pgrep -x Shot > /dev/null 2>&1; then
        say "Quitting Shot..."
        for id in "$ID" "$EARLIER_ID"; do
            osascript -e "tell application id \"$id\" to quit" > /dev/null 2>&1 || true
        done
        for _ in 1 2 3 4 5 6 7 8 9 10; do
            pgrep -x Shot > /dev/null 2>&1 || break
            sleep 0.5
        done
    fi

    if [ "$EVERYTHING" = 1 ]; then
        if [ "$TESTING" = 0 ]; then
            cleared=0
            for id in "$ID" "$EARLIER_ID"; do
                tccutil reset All "$id" > /dev/null 2>&1 && cleared=1
                defaults delete "$id" > /dev/null 2>&1 || true
            done
            [ "$cleared" = 1 ] || say "Couldn't clear Shot's permissions. Remove Shot in System Settings › Privacy & Security."
        fi
        for id in "$ID" "$EARLIER_ID"; do
            rm -f "$HOME_DIR/Library/Preferences/$id.plist" "$HOME_DIR/Library/HTTPStorages/$id.binarycookies"
            rm -rf \
                "$HOME_DIR/Library/Application Support/$id" \
                "$HOME_DIR/Library/Caches/$id" \
                "$HOME_DIR/Library/HTTPStorages/$id"
        done
        [ "$TESTING" = 0 ] && rm -rf "${TMPDIR:-/tmp}/Shot"
        say "Removed Shot's settings, permissions, saved versions and temporary files."
    fi

    if [ -n "$app" ]; then
        trash="$HOME_DIR/.Trash"
        mkdir -p "$trash"
        name="Shot.app"
        [ -e "$trash/$name" ] && name="Shot $(date +%H.%M.%S).app"
        mv "$app" "$trash/$name" || fail "couldn't move $app to the Trash."
        say "Moved Shot to the Trash."
    else
        say "Shot.app isn't in Applications, so there was no app to remove."
    fi

    if [ "$EVERYTHING" = 0 ]; then
        say "Kept your settings, permissions and saved versions. Run again with --everything to remove them too."
    fi
    if [ -e /usr/local/bin/shot ]; then
        say "An older version of Shot left a command at /usr/local/bin/shot. Remove it with: sudo rm /usr/local/bin/shot"
    fi
    say "If Shot was set to open at login, remove it in System Settings › General › Login Items & Extensions."
}

main "$@"
