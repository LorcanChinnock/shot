#!/bin/zsh
set -uo pipefail
cd "$(dirname "$0")/.."

if [[ ${GITHUB_ACTIONS:-} != true ]]; then
    print -u2 "error: this only runs on GitHub's throwaway runners."
    exit 1
fi
out=build/intel-probe
mkdir -p "$out"

timed() {
    local name=$1 started=$SECONDS
    shift
    perl -e 'alarm shift; exec @ARGV' 20 "$@" >"$out/$name.txt" 2>&1
    print "$name: exit $? after $((SECONDS - started)) s"
}

scripts/ci-allow-screen-recording.sh dev.lorcan.Shot.dev
sw_vers
sysctl -n machdep.cpu.brand_string
timed displays system_profiler SPDisplaysDataType
cat "$out/displays.txt"
timed screencapture screencapture -x "$out/system.png"

open build/ShotDev.app
sleep 6
pid=$(pgrep -x ShotDev)
sample "$pid" 2 -file "$out/idle.txt" >/dev/null 2>&1
open -a "$PWD/build/ShotDev.app" 'shot-dev://capture-fullscreen'
sleep 1
sample "$pid" 2 -file "$out/after-1s.txt" >/dev/null 2>&1
sleep 5
sample "$pid" 2 -file "$out/after-8s.txt" >/dev/null 2>&1
open -a "$PWD/build/ShotDev.app" 'shot-dev://copy-path'
sleep 3
timed screencapture-while-waiting screencapture -x "$out/screen.png"
sample replayd 2 -file "$out/replayd.txt" >/dev/null 2>&1
/usr/bin/log show --style compact --last 2m --debug --predicate 'process == "ShotDev" OR process == "replayd" OR (process == "tccd" AND eventMessage CONTAINS "lorcan")' >"$out/log.txt" 2>&1
osascript -e 'clipboard info' >"$out/clipboard.txt" 2>&1
grep -A25 'com.apple.main-thread' "$out/after-8s.txt"
grep 'dev.lorcan' "$out/log.txt" | tail -20
pkill -x ShotDev
exit 0
