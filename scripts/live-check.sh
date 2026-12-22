#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

name=Shot
repository="https://github.com/LorcanChinnock/shot"
install_url="${LIVE_CHECK_INSTALL_URL:-https://shot.lorcanwashere.com/install.sh}"
feed_url="${LIVE_CHECK_FEED_URL:-$repository/releases/latest/download/appcast.xml}"

work="$(mktemp -d)"
destination="${1:-$work/Applications}"
mkdir -p "$destination"
app="$destination/$name.app"

fail() { printf '::error::%s\n' "$*" >&2; exit 1; }
plist() { /usr/libexec/PlistBuddy -c "Print :$1" "$2"; }
fetch() { curl -fsSL --retry 5 --retry-delay 5 "$@"; }

latest="$(fetch -o /dev/null -w '%{url_effective}' "$repository/releases/latest")" || fail "couldn't find the latest release"
version="${EXPECTED_VERSION:-${latest##*/}}"
version="${version#v}"
[ "${latest##*/v}" = "$version" ] || fail "the latest release is ${latest##*/}, not v$version"

fetch "$install_url" -o "$work/install.sh" || fail "couldn't download $install_url"
SHOT_INSTALL_DEST="$destination" bash "$work/install.sh" --no-open || fail "the install command failed"
[ -d "$app" ] || fail "the install command didn't put $name.app in $destination"
installed="$(plist CFBundleShortVersionString "$app/Contents/Info.plist")"
[ "$installed" = "$version" ] || fail "the install command installed $installed, not $version"
codesign --verify --deep --strict "$app" || fail "the installed app's signature doesn't verify"
xcrun stapler validate -q "$app" || fail "the installed app has no notarization ticket, so a downloaded copy would warn"
echo "ok  the install command installs $name $version"

[ "$(plist SUFeedURL "$app/Contents/Info.plist")" = "$repository/releases/latest/download/appcast.xml" ] || fail "the installed app reads a different update file"
public_key="$(plist SUPublicEDKey Resources/Info.plist)"
[ "$(plist SUPublicEDKey "$app/Contents/Info.plist")" = "$public_key" ] || fail "the installed app trusts a different update key"

fetch "$feed_url" -o "$work/appcast.xml" || fail "couldn't download the update file"
python3 -I - "$work/appcast.xml" > "$work/update" <<'PY' || fail "couldn't read the update file"
import sys
import xml.etree.ElementTree as ElementTree

sparkle = "{http://www.andymatuschak.org/xml-namespaces/sparkle}"
item = ElementTree.parse(sys.argv[1]).find("channel/item")
enclosure = item.find("enclosure")
print(item.findtext(sparkle + "shortVersionString"))
print(item.findtext(sparkle + "version"))
print(enclosure.get("url"))
print(enclosure.get("length"))
print(enclosure.get(sparkle + "edSignature"))
PY
{ read -r feed_version; read -r feed_build; read -r feed_zip; read -r feed_length; read -r feed_signature; } < "$work/update"
[ "$feed_version" = "$version" ] || fail "the update file offers $feed_version, not $version"
[ "$feed_build" = "$(plist CFBundleVersion "$app/Contents/Info.plist")" ] || fail "the update file's build number, $feed_build, isn't the installed app's"

fetch "$feed_zip" -o "$work/update.zip" || fail "couldn't download the update, $feed_zip"
[ "$(stat -f %z "$work/update.zip")" = "$feed_length" ] || fail "the update isn't the size the update file says"
fetch "$repository/releases/download/v$version/SHA256SUMS" -o "$work/SHA256SUMS" || fail "couldn't download the checksums"
checksum="$(awk -v zip="${feed_zip##*/}" '$2 == zip { print $1 }' "$work/SHA256SUMS")"
[ "$(shasum -a 256 "$work/update.zip" | cut -d ' ' -f 1)" = "$checksum" ] || fail "the update doesn't match its published checksum"

cat > "$work/verify.swift" <<'SWIFT'
import CryptoKit
import Foundation

let arguments = CommandLine.arguments
let key = try Curve25519.Signing.PublicKey(rawRepresentation: Data(base64Encoded: arguments[1])!)
let signature = Data(base64Encoded: arguments[2])!
let update = try Data(contentsOf: URL(fileURLWithPath: arguments[3]))
exit(key.isValidSignature(signature, for: update) ? 0 : 1)
SWIFT
xcrun swift "$work/verify.swift" "$public_key" "$feed_signature" "$work/update.zip" || fail "installed copies would refuse the update, because its signature is wrong"
echo "ok  installed copies can update to $name $version"

fetch "$repository/releases/download/v$version/$name.dmg" -o "$work/$name.dmg" || fail "couldn't download $name.dmg"
checksum="$(awk -v file="$name.dmg" '$2 == file { print $1 }' "$work/SHA256SUMS")"
[ "$(shasum -a 256 "$work/$name.dmg" | cut -d ' ' -f 1)" = "$checksum" ] || fail "$name.dmg doesn't match its published checksum"
xcrun stapler validate -q "$work/$name.dmg" || fail "$name.dmg has no notarization ticket, so it would warn when opened"
spctl --assess --type open --context context:primary-signature "$work/$name.dmg" || fail "macOS won't open $name.dmg without a warning"
hdiutil attach -nobrowse -readonly -mountpoint "$work/mount" "$work/$name.dmg" > /dev/null || fail "couldn't open $name.dmg"
in_dmg="$(plist CFBundleShortVersionString "$work/mount/$name.app/Contents/Info.plist" || true)"
link="$(readlink "$work/mount/Applications" || true)"
dmg_verdict="$(spctl --assess --type execute "$work/mount/$name.app" 2>&1 || true)"
dmg_staple="$(xcrun stapler validate -q "$work/mount/$name.app" > /dev/null 2>&1 && echo ok || echo missing)"
hdiutil detach "$work/mount" -quiet
[ "$in_dmg" = "$version" ] || fail "$name.dmg holds $in_dmg, not $version"
[ "$link" = /Applications ] || fail "$name.dmg has no Applications folder to drag $name into"
[ "$dmg_staple" = ok ] || fail "the $name in $name.dmg has no notarization ticket"
[ -z "$dmg_verdict" ] || fail "macOS won't open the $name in $name.dmg: $dmg_verdict"
fetch -o /dev/null "$repository/releases/latest/download/$name.dmg" || fail "the site's download link, releases/latest/download/$name.dmg, is broken"
echo "ok  $name.dmg is notarized and holds $name $version"
