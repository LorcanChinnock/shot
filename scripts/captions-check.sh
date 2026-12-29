#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")/.."

if [[ ${GITHUB_ACTIONS:-} != true ]]; then
    print -u2 "error: this edits the Mac's privacy database, so it only runs on GitHub's throwaway runners."
    exit 1
fi

app=${1:-build/DerivedData/Build/Products/Debug/ShotDev.app}
app=${app:A}
out=${CAPTIONS_OUTPUT:-build/captions}
bundle_id=com.lorcanwashere.Shot.dev
projects="$HOME/Library/Application Support/$bundle_id/Projects"
sentences=(
    "The morning train leaves the station at seven."
    "Every garden needs water during the summer."
    "Our kitchen window looks over the harbour."
    "Please bring an umbrella to the concert."
)
heard=(train garden kitchen umbrella)
mkdir -p "$out"
out=${out:A}
started_at=$(date '+%Y-%m-%d %H:%M:%S')

allow() {
    sudo sqlite3 "$1" "INSERT OR REPLACE INTO access (service, client, client_type, auth_value, auth_reason, auth_version, indirect_object_identifier, flags, last_modified) VALUES ('$2', '$3', $4, 2, 4, 1, '$5', 0, $(date +%s));"
}

allow_everything() {
    local system="/Library/Application Support/com.apple.TCC/TCC.db"
    local user="$HOME/Library/Application Support/com.apple.TCC/TCC.db" client
    scripts/ci-allow-screen-recording.sh "$bundle_id"
    allow "$user" kTCCServiceSpeechRecognition "$bundle_id" 0 UNUSED
    for client in /bin/zsh /bin/bash /usr/bin/osascript /opt/hca/hosted-compute-agent /usr/local/opt/runner/provisioner/provisioner; do
        allow "$system" kTCCServiceAccessibility "$client" 1 UNUSED
        allow "$user" kTCCServiceAppleEvents "$client" 1 com.apple.systemevents
    done
    sudo killall tccd 2>/dev/null || true
}

turn_on_dictation() {
    defaults write com.apple.assistant.support "Dictation Enabled" -bool true
    defaults write com.apple.assistant.support "Assistant Enabled" -bool true
    defaults write com.apple.HIToolbox AppleDictationAutoEnable -bool true
    defaults write com.apple.speech.recognition.AppleSpeechRecognition.prefs DictationIMMasterDictationEnabled -bool true
    killall cfprefsd assistantd localspeechrecognition corespeechd 2>/dev/null || true
    sleep 3
}

make_recording() {
    local spoken
    spoken=${(j: [[slnc 2000]] :)sentences}
    say -v Samantha -r 160 -o "$out/speech.aiff" "$spoken"
    swift scripts/speech-movie.swift "$out/speech.aiff" "$out/speech.mp4"
}

wait_for() {
    local deadline=$((SECONDS + $1))
    shift
    while (( SECONDS < deadline )); do
        "$@" && return 0
        sleep 1
    done
    return 1
}

app_log() {
    /usr/bin/log show --style compact --start "$started_at" --predicate "subsystem == \"$bundle_id\"" || true
}

logged() {
    app_log | grep -qE -- "$1"
}

press() {
    osascript -l JavaScript -e '
        function run(argv) {
            const process = Application("System Events").processes.byName("ShotDev")
            process.frontmost = true
            for (const window of process.windows()) {
                for (const element of window.entireContents()) {
                    try {
                        if (element.role() === "AXButton" && element.attributes.byName("AXIdentifier").value() === argv[0]) {
                            element.actions.byName("AXPress").perform()
                            return "pressed"
                        }
                    } catch (error) {}
                }
            }
            throw new Error("no button showing " + argv[0])
        }' "$1"
}

controls() {
    osascript -l JavaScript -e '
        function run() {
            const process = Application("System Events").processes.byName("ShotDev")
            const lines = ["frontmost: " + process.frontmost(), "windows: " + process.windows().length]
            for (const window of process.windows()) {
                for (const element of window.entireContents()) {
                    const line = []
                    for (const read of [() => element.role(), () => element.attributes.byName("AXIdentifier").value(), () => element.description()]) {
                        try { line.push(read() || "") } catch (error) { line.push("?") }
                    }
                    lines.push(line.join("\t"))
                }
            }
            return lines.join("\n")
        }'
}

finish() {
    screencapture -x "$out/end.png" || true
    app_log > "$out/app.log"
    pkill -x ShotDev || true
}
trap finish EXIT

fail() {
    print -u2 "FAIL  $1"
    controls > "$out/controls.txt" 2>&1 || true
    app_log | tail -40
    exit 1
}

allow_everything
turn_on_dictation
make_recording
rm -rf "$projects"
defaults write "$bundle_id" SUHasLaunchedBefore -bool true
defaults write "$bundle_id" onboarding -string done
open "$app"
wait_for 20 pgrep -x ShotDev >/dev/null || fail "ShotDev didn't start"
sleep 3
open -a "$app" "shot-dev://edit-video?path=$out/speech.mp4"
wait_for 30 logged 'Video editor opened' || fail "the video editor didn't open"
sleep 3
screencapture -x "$out/editor.png"
wait_for 60 press captions.bubble || fail "the Captions button wasn't found"
wait_for 120 logged 'Made [0-9]+ captions|Captions failed' || fail "no captions after two minutes"
if logged 'Captions failed'; then
    fail "ShotDev couldn't make captions"
fi
screencapture -x "$out/captions.png"
osascript -e 'tell application "System Events" to keystroke "s" using command down'
wait_for 60 logged 'Saved edited video|Saved a copy' || fail "the video didn't save"
sleep 2

saved=$({ find "$projects" -name '*.json' -exec cat {} + 2>/dev/null || true; } | tr '[:upper:]' '[:lower:]')
[[ -n $saved ]] || fail "no saved project was found"
missing=0
for word in $heard; do
    if [[ $saved == *$word* ]]; then
        print "pass  the sentence with \"$word\" has a caption"
    else
        print "FAIL  the sentence with \"$word\" has no caption"
        missing=$((missing + 1))
    fi
done
app_log | grep -oE 'Made [0-9]+ captions' | tail -1
(( missing == 0 ))
