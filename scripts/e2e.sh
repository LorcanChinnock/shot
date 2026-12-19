#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")/.."

subsystem=dev.lorcan.Shot.dev
reports="$HOME/Library/Logs/DiagnosticReports"
started_at=$SECONDS
passed=0
failed=0

send() {
    scripts/shotdev-open.sh "shot-dev://$1" >/dev/null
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

copy_path_points_at_the_capture() {
    local file
    file=$(newest_path) || return 1
    is_image "$file"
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

shotdev_log() {
    /usr/bin/log show --style compact --last "$(( (SECONDS - started_at) / 60 + 2 ))m" --predicate "subsystem == \"$subsystem\"" || true
}

the_editor_opens_a_capture() {
    local file encoded
    file=$(newest_path) || return 1
    encoded=$(osascript -l JavaScript -e 'function run(argv) { return encodeURIComponent(argv[0]) }' "$file")
    send "annotate?path=$encoded"
    wait_for 10 eval 'shotdev_log | grep -q "Editor opened"'
}

logged_no_errors() {
    local entries errors
    entries=$(shotdev_log)
    [[ $entries == *"Action received"* ]] || { print -u2 "the log showed none of ShotDev's actions"; return 1 }
    errors=$(print -r -- "$entries" | awk '$3 == "E" || $3 == "F"')
    [[ -z $errors ]] || { print -r -- "$errors"; return 1 }
}

left_no_crash_report() {
    [[ -z $(find "$reports" -name 'ShotDev*' -mmin -$(( (SECONDS - started_at) / 60 + 1 )) 2>/dev/null) ]]
}

make run >/dev/null
wait_for 20 pgrep -x ShotDev >/dev/null || { print -u2 "error: ShotDev didn't start"; exit 1; }
sleep 3

journey "a full-screen capture puts an image on the clipboard" full_screen_copies_an_image
journey "copy-path gives the newest capture's file" copy_path_points_at_the_capture
journey "the timer takes another capture" timer_takes_a_new_capture
journey "the editor opens the capture" the_editor_opens_a_capture
journey "a recording stops and saves a movie" a_recording_stops_and_saves_a_movie
journey "ShotDev logged no errors" logged_no_errors
journey "ShotDev left no crash report" left_no_crash_report

make stop >/dev/null
print "$passed passed, $failed failed"
(( failed == 0 ))
