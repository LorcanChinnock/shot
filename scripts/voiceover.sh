#!/bin/bash
set -u
cd "$(dirname "$0")/.." || exit 1

if [ "${GITHUB_ACTIONS:-}" != true ]; then
    echo "This changes protected VoiceOver settings, so it only runs on a GitHub runner, which is thrown away afterwards."
    exit 1
fi

app=$(cd "${1:-build/DerivedData/Build/Products/Debug/ShotDev.app}" && pwd) || exit 1
out=${VOICEOVER_OUTPUT:-build/voiceover}
transcript="$out/transcript.txt"
failures=0
mkdir -p "$out"

ask() { perl -e 'alarm 15; exec @ARGV' osascript -e "$1" 2>&1; }
between_items='missing value'
item_now() { ask 'tell application "VoiceOver" to return text under cursor of vo cursor'; }
under() {
    local heard tries=0
    heard=$(item_now)
    while [ "$heard" = "$between_items" ] && [ "$tries" -lt 8 ]; do
        sleep 0.25
        heard=$(item_now)
        tries=$((tries + 1))
    done
    printf '%s\n' "$heard"
}
snapshot() { printf '%s|%s' "$(under)" "$(ask 'tell application "VoiceOver" to return content of last phrase')"; }
await() {
    local deadline=$((SECONDS + $1 + 1))
    shift
    until "$@"; do
        [ "$SECONDS" -lt "$deadline" ] || return 1
        sleep 0.2
    done
}
changed_from() { [ "$(snapshot)" != "$1" ]; }
press() {
    local before
    before=$(snapshot)
    ask "tell application \"System Events\" to key code $1 using {control down, option down${2:+, $2}}" >/dev/null
    await "${3:-1}" changed_from "$before"
}
right() { press 124; }
into() { press 125 'shift down' 2; }
out_of() { press 126 'shift down' 2; }
to_first_item() { press 115 '' 2; }
picture() { screencapture -x "$out/$1.png"; }
tell() { echo "$1" | tee -a "$transcript"; }

unnamed='^(button|pop up button|menu button|image|slider|check ?box|radio button|toggle button|group|unknown|missing value)?$'

container='(group|toolbar|scroll area)$'

walk() {
    local name=$1 limit=$2 heard after step depth=0 silent=0 entered="" list="$out/$1.txt" control
    shift 2
    tell "== $name"
    : > "$list"
    out_of
    out_of
    to_first_item
    for step in $(seq 1 "$limit"); do
        heard=$(under)
        tell "$step. $heard"
        echo "$heard" >> "$list"
        if printf '%s' "$heard" | grep -qiE "$unnamed"; then
            silent=$((silent + 1))
        fi
        if printf '%s' "$heard" | grep -qiE "$container" && ! printf '%s' "$entered" | grep -qxF "$heard"; then
            entered="$entered$heard
"
            into
            [ "$(under)" = "$heard" ] || { depth=$((depth + 1)); continue; }
        fi
        right
        after=$(under)
        while [ "$after" = "$heard" ] && [ "$depth" -gt 0 ]; do
            out_of
            depth=$((depth - 1))
            heard=$(under)
            right
            after=$(under)
        done
        [ "$after" != "$heard" ] || break
    done
    picture "$name"
    for control in "$@"; do
        if ! grep -qE "$control" "$list"; then
            tell "FAIL  $name: never heard $control"
            failures=$((failures + 1))
        fi
    done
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

press_share() {
    perl -e 'alarm 30; exec @ARGV' osascript -l JavaScript -e '
        function run() {
            for (const window of Application("System Events").processes.byName("ShotDev").windows()) {
                for (const element of window.entireContents()) {
                    try {
                        if (element.role() !== "AXButton" || element.attributes.byName("AXIdentifier").value() !== "square.and.arrow.up") continue
                    } catch (error) { continue }
                    element.actions.byName("AXPress").perform()
                    return "pressed"
                }
            }
            throw new Error("no Share button")
        }' 2>&1
}
last_phrase() { ask 'tell application "VoiceOver" to return content of last phrase'; }
said() { last_phrase | grep -qF "$1"; }
hears() {
    if await 6 said "$2"; then
        tell "pass  $1: heard $2"
    else
        tell "FAIL  $1: wanted $2, last heard $(last_phrase)"
        failures=$((failures + 1))
    fi
}
share_menu() {
    local row
    tell "== share menu: $(press_share)"
    sleep 2
    ask 'tell application "System Events" to key code 125' >/dev/null
    sleep 2
    for row in Messages Email; do
        ask 'tell application "System Events" to key code 125' >/dev/null
        hears "down arrow in the Share menu" "$row"
    done
    picture share-menu
    ask 'tell application "System Events" to key code 53' >/dev/null
    sleep 1
}

front_app() { ask 'tell application "System Events" to return name of first process whose frontmost is true'; }
shot_in_front() { [ "$(front_app)" = ShotDev ]; }
voiceover_answers() { ask 'tell application "VoiceOver" to return text under cursor of vo cursor' >/dev/null; }
send() {
    open -a "$app" "shot-dev://$1" || { tell "FAIL  couldn't send $1 to ShotDev"; exit 1; }
    await 5 shot_in_front || ask 'tell application "System Events" to set frontmost of process "ShotDev" to true' >/dev/null
    sleep 1
    tell "front app after $1: $(front_app)"
    tell "windows: $(ask 'tell application "System Events" to return name of windows of process "ShotDev"')"
}

allow_scripting
scripts/ci-allow-screen-recording.sh com.lorcanwashere.Shot.dev
defaults write com.lorcanwashere.Shot.dev SUHasLaunchedBefore -bool true
defaults write com.lorcanwashere.Shot.dev onboarding -string "done"
(/System/Library/CoreServices/VoiceOver.app/Contents/MacOS/VoiceOverStarter &) 2>/dev/null
await 20 voiceover_answers

open "$app"
await 20 pgrep -x ShotDev >/dev/null || { tell "FAIL  ShotDev didn't start"; exit 1; }
sleep 3

image="$PWD/$out/sample.png"
screencapture -x "$image"
send "annotate?path=$image"
walk editor 80 Arrow Text Redact Crop Sticker Copy '^Canvas.*group'
share_menu
ask 'tell application "System Events" to keystroke "w" using command down' >/dev/null
sleep 2
send screenshot
walk capture-bar 30 Area Window Ratio Magnifier Crosshair Size

pkill -x ShotDev
ask 'tell application "VoiceOver" to quit' >/dev/null
[ "$failures" -eq 0 ]
