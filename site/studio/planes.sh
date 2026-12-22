#!/bin/bash
set -euo pipefail
take=${1:-$HOME/Movies/shot-site-takes/hero3.mov}
out=${2:-$(cd "$(dirname "$0")/.." && pwd)/public/media/home}
mkdir -p "$out"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

encode() {
  local master=$1 name=$2 width=$3
  local scale="scale=$width:-2:flags=lanczos,format=yuv420p"
  ffmpeg -loglevel error -y -i "$master" -an -vf "$scale" -c:v libsvtav1 -preset 5 -crf 46 -g 240 -svtav1-params "tune=0:scm=1:log-level=0" -movflags +faststart "$out/$name.av1.mp4"
  ffmpeg -loglevel error -y -i "$master" -an -vf "$scale" -c:v libx265 -preset slow -crf 26 -tag:v hvc1 -x265-params log-level=error:keyint=120 -movflags +faststart "$out/$name.hevc.mp4"
  ffmpeg -loglevel error -y -i "$master" -an -vf "$scale" -c:v libx264 -preset slow -tune animation -crf 23 -g 120 -movflags +faststart "$out/$name.mp4"
}

cut() {
  local name=$1 from=$2 to=$3 crop=$4 width=$5 small=$6
  local master="$work/$name.mov"
  TAKE_SCRIPT="$(dirname "$0")/takes/${TAKE_SCRIPT_NAME:-hero-smooth.txt}" python3 "$(dirname "$0")/ramp.py" "$take" "$from" "$to" "$crop" "$master"
  encode "$master" "$name" "$width"
  encode "$master" "$name-small" "$small"
  ffmpeg -loglevel error -y -i "$master" -frames:v 1 -vf "scale=$width:-2:flags=lanczos" "$work/$name.png"
  cwebp -quiet -q 80 "$work/$name.png" -o "$out/$name.webp"
  ffmpeg -loglevel error -y -i "$master" -frames:v 1 -vf "scale=$small:-2:flags=lanczos" "$work/$name-small.png"
  cwebp -quiet -q 80 "$work/$name-small.png" -o "$out/$name-small.webp"
}

only=${3:-}
[ -z "$only" ] || [ "$only" = capture ] && cut capture 5.9 10.6 2000:1280:36:240 1600 800
[ -z "$only" ] || [ "$only" = editor ] && cut editor 15.8 34.8 2224:1000:328:20 1600 800
[ -z "$only" ] || [ "$only" = paste ] && cut paste 37.65 41.2 760:1200:2044:280 760 380
ls -la "$out"
