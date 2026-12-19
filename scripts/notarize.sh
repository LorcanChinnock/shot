#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

app="${1:?usage: scripts/notarize.sh path/to/App.app}"
: "${NOTARY_KEY_PATH:?set it to the App Store Connect API key file}"
: "${NOTARY_KEY_ID:?set it to the API key ID}"
: "${NOTARY_ISSUER_ID:?set it to the API issuer ID}"
credentials=(--key "$NOTARY_KEY_PATH" --key-id "$NOTARY_KEY_ID" --issuer "$NOTARY_ISSUER_ID")

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

ditto -c -k --keepParent "$app" "$work/submission.zip"
xcrun notarytool submit "$work/submission.zip" "${credentials[@]}" --wait --timeout 30m --output-format json > "$work/result.json" || true
id="$(plutil -extract id raw "$work/result.json" 2>/dev/null || true)"
status="$(plutil -extract status raw "$work/result.json" 2>/dev/null || true)"
if [ "$status" != Accepted ]; then
    echo "error: Apple didn't notarize $app (status: ${status:-none})." >&2
    cat "$work/result.json" >&2
    if [ -n "$id" ]; then
        xcrun notarytool log "$id" "${credentials[@]}" >&2 || true
    fi
    exit 1
fi

xcrun stapler staple "$app"
codesign --verify --deep --strict "$app"
spctl --assess --type execute --verbose=2 "$app"
echo "Notarized $app ($id)"
