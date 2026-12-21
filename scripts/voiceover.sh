#!/bin/bash
set -u
cd "$(dirname "$0")/.." || exit 1

if [ "${GITHUB_ACTIONS:-}" != true ]; then
    echo "This changes protected VoiceOver settings, so it only runs on a GitHub runner, which is thrown away afterwards."
    exit 1
fi

app=${1:-build/DerivedData/Build/Products/Debug/ShotDev.app}
out=${VOICEOVER_OUTPUT:-build/voiceover}
transcript="$out/transcript.txt"
failures=0
mkdir -p "$out"

ask() { perl -e 'alarm 15; exec @ARGV' osascript -e "$1" 2>&1; }
under() { ask 'tell application "VoiceOver" to return text under cursor of vo cursor'; }
press() {
    ask "tell application \"System Events\" to key code $1 using {control down, option down${2:+, $2}}" >/dev/null
    sleep "${3:-1}"
}
right() { press 124; }
into() { press 125 'shift down' 2; }
picture() { screencapture -x "$out/$1.png"; }
tell() { echo "$1" | tee -a "$transcript"; }

unnamed='^(button|pop up button|menu button|image|slider|check ?box|radio button|toggle button|group|unknown)?$'

walk() {
    local name=$1 heard previous="" step silent=0
    tell "== $name"
    into
    for step in $(seq 1 "${2:-20}"); do
        heard=$(under)
        tell "$step. $heard"
        if printf '%s' "$heard" | grep -qiE "$unnamed"; then
            silent=$((silent + 1))
        fi
        [ "$heard" != "$previous" ] || break
        previous=$heard
        right
    done
    picture "$name"
    if [ "$silent" -gt 0 ]; then
        tell "FAIL  $name: $silent controls have no name"
        failures=$((failures + 1))
    fi
}

allow_scripting() {
    local db="$HOME/Library/Application Support/com.apple.TCC/TCC.db" client
    for client in /opt/hca/hosted-compute-agent /usr/local/opt/runner/provisioner/provisioner /bin/bash /usr/bin/osascript; do
        sqlite3 "$db" "insert or replace into access (service, client, client_type, auth_value, auth_reason, auth_version, indirect_object_identifier_type, indirect_object_identifier) values ('kTCCServiceAppleEvents', '$client', 1, 2, 3, 1, 0, 'com.apple.VoiceOver')"
    done
    sudo sh -c 'printf a > /private/var/db/Accessibility/.VoiceOverAppleScriptEnabled'
    defaults write com.apple.VoiceOver4/default SCREnableAppleScript -bool true
    defaults write com.apple.VoiceOverTraining doNotShowSplashScreen -bool true
    defaults write com.apple.HIToolbox AppleDictationAutoEnable -bool false
}

send() { open -a "$app" "shot-dev://$1"; sleep 6; }

allow_scripting
scripts/ci-allow-screen-recording.sh dev.lorcan.Shot.dev
defaults write dev.lorcan.Shot.dev SUHasLaunchedBefore -bool true
(/System/Library/CoreServices/VoiceOver.app/Contents/MacOS/VoiceOverStarter &) 2>/dev/null
sleep 8

image="$PWD/$out/sample.png"
screencapture -x "$image"
send screenshot
walk capture-bar
ask 'tell application "System Events" to key code 53' >/dev/null
sleep 2
send "annotate?path=$image"
walk editor 40

pkill -x ShotDev
ask 'tell application "VoiceOver" to quit' >/dev/null
[ "$failures" -eq 0 ]
