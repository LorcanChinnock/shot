#!/bin/sh
set -eu
cd "$(dirname "$0")/.."

if xcode-select -p | grep -q CommandLineTools; then
    if [ -d /Applications/Xcode.app ]; then
        export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
    else
        echo "error: building Shot needs Xcode, and only the Command Line Tools are installed. Install Xcode from the App Store." >&2
        exit 1
    fi
fi

has_identity() {
    security find-identity -p codesigning | grep -q "\"$1\""
}

if [ -n "${SHOT_SIGN_IDENTITY:-}" ]; then
    set -- "$@" CODE_SIGN_IDENTITY="$SHOT_SIGN_IDENTITY"
elif [ ! -f Config/Local.xcconfig ] && ! has_identity "Shot Dev"; then
    echo "warning: signing identity 'Shot Dev' not found; signing ad hoc. Run scripts/make-dev-cert.sh so the Screen Recording permission survives rebuilds." >&2
    set -- "$@" CODE_SIGN_IDENTITY=-
fi

derived="${DERIVED_DATA:-build/DerivedData}"
status=0
xcodebuild -project Shot.xcodeproj -derivedDataPath "$derived" "$@" || status=$?

lsregister=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
find "$derived/Build" -maxdepth 6 -name "*.app" -path "*Products*" -prune 2>/dev/null | while read -r app; do
    "$lsregister" -u "$app" 2>/dev/null || true
done
exit "$status"
