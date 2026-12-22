#!/bin/bash
set -euo pipefail
name=$1
script=$2
takes=${SHOT_TAKES:-$HOME/Movies/shot-site-takes}
here=$(cd "$(dirname "$0")" && pwd)
tools=$(cd "$here/../.." && pwd)/build/studio
mkdir -p "$takes"
rm -f "$takes/$name.mov" "$takes/$name.marks"
"$tools/record" "$takes/$name.mov" --x "${REGION_X:-240}" --y "${REGION_Y:-200}" --width "${REGION_W:-1440}" --height "${REGION_H:-780}" &
recorder=$!
sleep 1.5
(cd "$here/../.." && "$tools/drive" "$here/takes/$script") | tee "$takes/$name.marks"
sleep 0.5
kill -INT "$recorder"
wait "$recorder" || true
echo "$takes/$name.mov"
