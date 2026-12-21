#!/bin/bash
set -euo pipefail
takes=${SHOT_TAKES:-$HOME/Movies/shot-site-takes}
here=$(cd "$(dirname "$0")" && pwd)
out=${1:-$here/../public/media/features}
mkdir -p "$out"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

encode() {
  local master=$1 name=$2 width=$3
  local scale="scale=$width:-2:flags=lanczos,format=yuv420p"
  ffmpeg -loglevel error -y -i "$master" -an -vf "$scale" -c:v libsvtav1 -preset 5 -crf 46 -g 240 -svtav1-params "tune=0:scm=1:log-level=0" -movflags +faststart "$out/$name.av1.mp4"
  ffmpeg -loglevel error -y -i "$master" -an -vf "$scale" -c:v libx265 -preset slow -crf 27 -tag:v hvc1 -x265-params log-level=error:keyint=120 -movflags +faststart "$out/$name.hevc.mp4"
  ffmpeg -loglevel error -y -i "$master" -an -vf "$scale" -c:v libx264 -preset slow -tune animation -crf 24 -g 120 -movflags +faststart "$out/$name.mp4"
}

ramp() {
  local take=$1 script=$2 from=$3 to=$4 crop=$5 master=$6
  TAKE_SCRIPT="$here/takes/$script" python3 "$here/ramp.py" "$takes/$take.mov" "$from" "$to" "$crop" "$master"
}

finish() {
  local name=$1 master=$2
  encode "$master" "$name" 1600
  encode "$master" "$name-small" 800
  ffmpeg -loglevel error -y -i "$master" -frames:v 1 -vf "scale=1600:-2:flags=lanczos" "$work/$name.png"
  cwebp -quiet -q 80 "$work/$name.png" -o "$out/$name.webp"
}

only=${2:-}
if [ -z "$only" ] || [ "$only" = record ]; then
  ramp record4 record-smooth.txt 4.6 21.2 2080:1300:880:620 "$work/record.mov" | tee "$takes/record-cut.marks"
  finish record "$work/record.mov"
fi
if [ -z "$only" ] || [ "$only" = trim ]; then
  ramp trim4 trim-smooth.txt 2.6 25.5 2384:1490:728:280 "$work/trim.mov" | tee "$takes/trim-cut.marks"
  finish trim "$work/trim.mov"
fi
if [ -z "$only" ] || [ "$only" = find ]; then
  ramp find4 find-smooth.txt 3.6 14.5 2528:1580:656:258 "$work/find.mov" | tee "$takes/find-cut.marks"
  finish find "$work/find.mov"
fi
if [ -z "$only" ] || [ "$only" = scroll ]; then
  ramp scroll5 scroll-smooth.txt 4.6 21.6 2700:1688:920:600 "$work/scroll-a.mov" | tee "$takes/scroll-cut.marks"
  ramp scroll5b scroll-done-smooth.txt 1.3 4.6 2700:1688:920:600 "$work/scroll-b.mov" | tee -a "$takes/scroll-cut.marks"
  printf "file '%s'\nfile '%s'\n" "$work/scroll-a.mov" "$work/scroll-b.mov" > "$work/scroll.txt"
  ffmpeg -loglevel error -y -f concat -safe 0 -i "$work/scroll.txt" -c copy "$work/scroll.mov"
  finish scroll "$work/scroll.mov"
fi
ls -la "$out" | awk '{print $5, $9}'
