#!/bin/sh
set -eu
cd "$(dirname "$0")/.."

app=${1:-build/ShotDev.app}
name=$(basename "$app" .app)
seconds=${SMOKE_SECONDS:-8}
reports="$HOME/Library/Logs/DiagnosticReports"

[ -d "$app" ] || { echo "error: $app not found; run make bundle first" >&2; exit 1; }
pkill -x ShotDev 2>/dev/null || true
if [ "$name" != ShotDev ] && pgrep -x "$name" >/dev/null; then
    echo "error: $name is already running; quit it first" >&2
    exit 1
fi

"$app/Contents/MacOS/$name" &
pid=$!
sleep "$seconds"

if ! kill -0 "$pid" 2>/dev/null; then
    echo "error: $name exited within $seconds seconds" >&2
    wait "$pid" || echo "exit status $?" >&2
    cat "$reports/$name"* 2>/dev/null || true
    exit 1
fi

kill "$pid"
wait "$pid" 2>/dev/null || true
if ls "$reports/$name"* >/dev/null 2>&1; then
    echo "error: $name left a crash report" >&2
    cat "$reports/$name"*
    exit 1
fi
echo "$name stayed up for $seconds seconds"
