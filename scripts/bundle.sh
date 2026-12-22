#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

args=(-scheme Shot -configuration Release -destination generic/platform=macOS ARCHS="arm64 x86_64")
name=ShotDev
if [ "${SHOT_RELEASE:-}" = 1 ]; then
    name=Shot
    args+=(-onlyUsePackageVersionsFromResolvedFile SHOT_DISTRIBUTION=YES)
    identity="${SHOT_SIGN_IDENTITY:-}"
    if [ -z "$identity" ] || [ "$identity" = "-" ] || ! security find-identity -p codesigning | grep -q "\"$identity\""; then
        echo "error: set SHOT_SIGN_IDENTITY to the release signing identity; a release must not be signed ad hoc." >&2
        exit 1
    fi
    case "$identity" in
        "Developer ID Application: "*) args+=(OTHER_CODE_SIGN_FLAGS="--timestamp --options runtime") ;;
    esac
fi
build_number="$(git rev-list --count HEAD 2>/dev/null || echo 1)"
archive="build/$name.xcarchive"
app="build/$name.app"

rm -rf "$archive" "$app"
scripts/xcodebuild.sh "${args[@]}" CURRENT_PROJECT_VERSION="$build_number" -archivePath "$archive" -quiet archive
ditto "$archive/Products/Applications/$name.app" "$app"
codesign --verify --deep --strict "$app"
version="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$app/Contents/Info.plist")"
echo "Built $app $version ($build_number) for $(lipo -archs "$app/Contents/MacOS/$name")"
