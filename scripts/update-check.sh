#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")/.."

release=${1:?usage: scripts/update-check.sh release-folder}
if [[ ${GITHUB_ACTIONS:-} != true ]]; then
    print -u2 "error: this updates and opens the real app, so it only runs on GitHub's throwaway runners."
    exit 1
fi
name=Shot
repository=https://github.com/LorcanChinnock/shot
previous_feed=${UPDATE_CHECK_PREVIOUS_FEED:-$repository/releases/latest/download/appcast.xml}
sparkle_version=2.10.1
sparkle_sha256=1a856d2a9edb8e628de88121d7be04cf0e2167f8641650b78fca00b14244cf27
port=8765
work=$(mktemp -d)
server=
trap '[[ -z $server ]] || kill $server; pkill -x "$name" || true; rm -rf "$work"' EXIT

fetch() { curl -fsSL --retry 3 "$@" }
enclosure() { sed -n 's/.*<enclosure url="\([^"]*\.zip\)".*/\1/p' "$1" | head -n 1 }
feed_value() { sed -n "s/.*<sparkle:$2>\([^<]*\)<\/sparkle:$2>.*/\1/p" "$1" | head -n 1 }
plist() { /usr/libexec/PlistBuddy -c "Print :$1" "$app/Contents/Info.plist" }
fail() { print -u2 "error: $1"; exit 1 }

fetch "https://github.com/sparkle-project/Sparkle/releases/download/$sparkle_version/Sparkle-$sparkle_version.tar.xz" -o "$work/sparkle.tar.xz"
print "$sparkle_sha256  $work/sparkle.tar.xz" | shasum -a 256 -c - >/dev/null
mkdir "$work/sparkle" "$work/installed" "$work/feed"
tar -xf "$work/sparkle.tar.xz" -C "$work/sparkle"

fetch "$previous_feed" -o "$work/previous.xml"
fetch "$(enclosure "$work/previous.xml")" -o "$work/previous.zip"
ditto -x -k "$work/previous.zip" "$work/installed"
app="$work/installed/$name.app"
previous_build=$(plist CFBundleVersion)

new_url=$(enclosure "$release/appcast.xml")
[[ -n $new_url ]] || fail "the new update file lists no zip"
new_build=$(feed_value "$release/appcast.xml" version)
[[ $new_build != $previous_build ]] || fail "the previous release and the new one are both build $new_build"
cp "$release/${new_url:t}" "$work/feed/"
sed "s#${new_url:h}/#http://127.0.0.1:$port/#g" "$release/appcast.xml" > "$work/feed/appcast.xml"
python3 -m http.server $port --bind 127.0.0.1 --directory "$work/feed" >/dev/null 2>&1 &
server=$!
fetch --retry-connrefused --retry-delay 1 "http://127.0.0.1:$port/appcast.xml" -o /dev/null

cli=$(find "$work/sparkle" -path '*/sparkle.app/Contents/MacOS/sparkle' | head -n 1)
[[ -n $cli ]] || fail "Sparkle $sparkle_version has no command-line tool: $(find "$work/sparkle" -maxdepth 2)"
"$cli" --feed-url "http://127.0.0.1:$port/appcast.xml" --check-immediately --grant-automatic-checks --verbose "$app"

[[ $(plist CFBundleVersion) == $new_build ]] || fail "the app is still build $(plist CFBundleVersion), not $new_build"
codesign --verify --strict --deep "$app"
open -n "$app"
sleep 8
pgrep -x "$name" >/dev/null || fail "the updated app didn't stay open"
print "ok  build $previous_build updated to build $new_build and opened"
