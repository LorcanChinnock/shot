#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
LAB_DIR="${LAB_DIR:-/tmp/shot-scroll-lab}"
mkdir -p "$LAB_DIR/frames"
if [ ! -d "$LAB_DIR/node_modules/puppeteer-core" ]; then (cd "$LAB_DIR" && npm init -y >/dev/null && npm i puppeteer-core >/dev/null); fi
NODE_PATH="$LAB_DIR/node_modules" node scripts/scroll-lab/frames.cjs "$LAB_DIR/frames" "${1:-}"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
DERIVED_DATA=build/ScrollLab scripts/xcodebuild.sh -scheme ScrollLab -configuration Release -destination "platform=macOS,arch=$(uname -m)" -quiet build
LAB=build/ScrollLab/Build/Products/Release/ScrollLab
"$LAB" "$LAB_DIR/frames" "$LAB_DIR/out" "${1:-}"
