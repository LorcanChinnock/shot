#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")/.."

reports="$HOME/Library/Logs/DiagnosticReports"
built=${1:-}
app=${built:-build/DerivedData/Build/Products/Debug/ShotDev.app}
[[ -n $built ]] || make build >/dev/null
if [[ ! -d $app ]]; then
    print -u2 "error: there is no app at $app"
    exit 1
fi
app=${app:A}
plist() { /usr/libexec/PlistBuddy -c "Print :$1" "$app/Contents/Info.plist" }
executable=$(plist CFBundleExecutable)
subsystem=$(plist CFBundleIdentifier)
if [[ $executable != ShotDev && ${GITHUB_ACTIONS:-} != true ]]; then
    print -u2 "error: $executable is the app you use, so its tests only run on GitHub's throwaway runners."
    exit 1
fi
scheme=$(plist CFBundleURLTypes:0:CFBundleURLSchemes:0)
started_at=$SECONDS
start_marker=$(mktemp)
trap 'rm -f "$start_marker"; pkill -x "$executable" || true; scripts/dev.sh stop >/dev/null' EXIT
passed=0
failed=0

send() {
    pgrep -x "$executable" >/dev/null || { print -u2 "$executable isn't running"; return 1 }
    open -a "$app" "$scheme://$1"
}

wait_for() {
    local seconds=$1
    shift
    local deadline=$((SECONDS + seconds))
    while (( SECONDS < deadline )); do
        "$@" && return 0
        sleep 0.5
    done
    return 1
}

journey() {
    local name=$1
    shift
    if "$@"; then
        print "pass  $name"
        passed=$((passed + 1))
    else
        print "FAIL  $name"
        failed=$((failed + 1))
    fi
}

clipboard_has_image() {
    osascript -e 'clipboard info' 2>/dev/null | grep -qE 'PNGf|TIFF'
}

clipboard_path() {
    local file
    file=$(pbpaste)
    [[ -f $file ]] && print -r -- "$file"
}

newest_path() {
    print -n '' | pbcopy
    send copy-path
    wait_for 5 clipboard_path >/dev/null || return 1
    clipboard_path
}

is_image() {
    local width
    width=$(sips -g pixelWidth "$1" 2>/dev/null | awk '/pixelWidth/ { print $2 }')
    [[ -n $width && $width -gt 0 ]]
}

full_screen_copies_an_image() {
    print -n '' | pbcopy
    send capture-fullscreen
    wait_for 10 clipboard_has_image
}

the_capture_is_saved() {
    local file
    file=$(newest_path) || return 1
    [[ $file -nt $start_marker ]] && is_image "$file"
}

timer_takes_a_new_capture() {
    local before after
    before=$(newest_path) || before=""
    send 'capture-timer?seconds=1'
    sleep 4
    after=$(newest_path) || return 1
    [[ $after != "$before" ]] && is_image "$after"
}

a_recording_stops_and_saves_a_movie() {
    local before after size
    before=$(newest_path) || before=""
    send record-fullscreen
    sleep 6
    send record
    sleep 4
    after=$(newest_path) || return 1
    [[ $after != "$before" && $after == *.(mov|mp4) ]] || return 1
    size=$(stat -f %z "$after")
    (( size > 0 ))
}

app_log() {
    /usr/bin/log show --style compact --last "$(( (SECONDS - started_at) / 60 + 2 ))m" --predicate "subsystem == \"$subsystem\"" || true
}

the_editor_opens_a_capture() {
    local file encoded
    file=$(newest_path) || return 1
    encoded=$(osascript -l JavaScript -e 'function run(argv) { return encodeURIComponent(argv[0]) }' "$file")
    send "annotate?path=$encoded"
    wait_for 10 eval 'app_log | grep -q "Editor opened"'
}

logged_no_errors() {
    local entries errors
    entries=$(app_log)
    [[ $entries == *"Action received"* ]] || { print -u2 "the log showed none of $executable's actions"; return 1 }
    errors=$(print -r -- "$entries" | awk '$3 == "E" || $3 == "F"')
    [[ -z $errors ]] || { print -r -- "$errors"; return 1 }
}

left_no_crash_report() {
    [[ -z $(find "$reports" -name "$executable*" -mmin -$(( (SECONDS - started_at) / 60 + 1 )) 2>/dev/null) ]]
}

scripts/dev.sh prepare >/dev/null
open "$app"
wait_for 20 pgrep -x "$executable" >/dev/null || { print -u2 "error: $executable didn't start"; exit 1; }
sleep 3

journey "a full-screen capture puts an image on the clipboard" full_screen_copies_an_image
journey "the capture is saved and copy-path gives its file" the_capture_is_saved
journey "the timer takes another capture" timer_takes_a_new_capture
journey "the editor opens the capture" the_editor_opens_a_capture
journey "a recording stops and saves a movie" a_recording_stops_and_saves_a_movie
journey "$executable logged no errors" logged_no_errors
journey "$executable left no crash report" left_no_crash_report

print "$passed passed, $failed failed"
if (( failed > 0 )); then
    print "$executable's log:"
    app_log | tail -100
fi
(( failed == 0 ))
