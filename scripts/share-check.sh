#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")/.."

if [[ ${GITHUB_ACTIONS:-} != true ]]; then
    print -u2 "error: this edits the Mac's privacy database, so it only runs on GitHub's throwaway runners."
    exit 1
fi

app=${1:-build/DerivedData/Build/Products/Debug/ShotDev.app}
app=${app:A}
out=${SHARE_OUTPUT:-build/share}
bundle_id=com.lorcanwashere.Shot.dev
shared="$(getconf DARWIN_USER_TEMP_DIR)Shot/shared"
mkdir -p "$out"
out=${out:A}
capture="$out/Team lunch.png"
mark="$out/mark.png"
started_at=$(date '+%Y-%m-%d %H:%M:%S')
failures=0

user_database() {
    if (( $(sw_vers -productVersion | cut -d . -f 1) < 27 )); then
        print -r -- "$HOME/Library/Application Support/com.apple.TCC/TCC.db"
    else
        sudo find /private/var/containers/Data/ProtectedSystem -path '*/Data/Library/Application Support/com.apple.TCC/TCC.db' -type f | head -1
    fi
}

allow() {
    sudo sqlite3 "$1" "INSERT OR REPLACE INTO access (service, client, client_type, auth_value, auth_reason, auth_version, indirect_object_identifier, flags, last_modified) VALUES ('$2', '$3', 1, 2, 4, 1, '$4', 0, $(date +%s));"
}

prepare() {
    local user client
    user=$(user_database)
    scripts/ci-allow-screen-recording.sh "$bundle_id"
    for client in /bin/zsh /bin/bash /usr/bin/osascript /opt/hca/hosted-compute-agent /usr/local/opt/runner/provisioner/provisioner; do
        allow "/Library/Application Support/com.apple.TCC/TCC.db" kTCCServiceAccessibility "$client" UNUSED
        allow "$user" kTCCServiceAppleEvents "$client" com.apple.systemevents
    done
    sudo killall tccd 2>/dev/null || true
    defaults write "$bundle_id" SUHasLaunchedBefore -bool true
    defaults write "$bundle_id" onboarding -string done
}

picture() {
    python3 - "$@" <<'PY'
import struct, sys, zlib
path, width, height, *colour = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), *map(int, sys.argv[4:7])
rows = (b"\0" + bytes(colour) * width) * height
chunk = lambda kind, data: struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
with open(path, "wb") as file:
    file.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(rows)) + chunk(b"IEND", b""))
PY
}

red_pixels() {
    sips -s format bmp "$1" --out "$out/look.bmp" >/dev/null
    python3 - "$out/look.bmp" <<'PY'
import struct, sys
data = open(sys.argv[1], "rb").read()
start, width, height, depth = struct.unpack_from("<I", data, 10)[0], *struct.unpack_from("<ii", data, 18), struct.unpack_from("<H", data, 28)[0]
step, stride = depth // 8, (width * depth + 31) // 32 * 4
print(sum(data[at + 2] > 200 and data[at + 1] < 90 and data[at] < 90 for row in range(abs(height)) for at in range(start + row * stride, start + row * stride + width * step, step)))
PY
}

wait_for() {
    local deadline=$((SECONDS + $1))
    shift
    while (( SECONDS < deadline )); do
        "$@" && return 0
        sleep 1
    done
    return 1
}

app_log() {
    /usr/bin/log show --style compact --start "$started_at" --predicate "subsystem == \"$bundle_id\"" || true
}

controls() {
    osascript -l JavaScript -e '
        function run() {
            const process = Application("System Events").processes.byName("ShotDev")
            const lines = []
            const read = (get) => { try { const found = get(); return found === null || found === undefined ? "" : String(found) } catch (error) { return "?" } }
            for (const window of process.windows()) {
                lines.push("WINDOW\t" + [() => window.subrole(), () => window.name(), () => window.position().join(","), () => window.size().join(",")].map(read).join("\t"))
                for (const element of window.entireContents()) {
                    lines.push([() => element.role(), () => element.attributes.byName("AXIdentifier").value(), () => element.name(), () => element.description(), () => element.value(), () => element.position().join(",")].map(read).join("\t"))
                }
            }
            return lines.join("\n")
        }' 2>&1 || true
}

all_windows() {
    osascript -l JavaScript -e '
        function run() {
            const lines = []
            for (const process of Application("System Events").processes()) {
                try {
                    for (const window of process.windows()) lines.push([process.name(), window.subrole(), window.name(), window.position().join(","), window.size().join(",")].join("\t"))
                } catch (error) {}
            }
            return lines.join("\n")
        }' 2>&1 || true
}

look() {
    screencapture -x "$out/$1.png" || true
    { all_windows; print "== ShotDev"; controls } > "$out/$1.txt"
}

to_front() {
    osascript -e 'tell application "System Events" to set frontmost of process "ShotDev" to true' >/dev/null
    sleep 1
}

keys() { osascript -e "tell application \"System Events\" to keystroke \"$1\"${2:+ using $2}" >/dev/null }
code() { osascript -e "tell application \"System Events\" to key code $1" >/dev/null }

press_button() {
    osascript -l JavaScript -e '
        function run(argv) {
            const [subrole, symbol, place] = argv
            for (const window of Application("System Events").processes.byName("ShotDev").windows()) {
                if (window.subrole() !== subrole) continue
                const buttons = window.entireContents().filter((element) => {
                    try { return element.role() === "AXButton" && (!symbol || element.attributes.byName("AXIdentifier").value() === symbol) } catch (error) { return false }
                })
                if (buttons.length > place) {
                    buttons[place].actions.byName("AXPress").perform()
                    return "pressed"
                }
            }
            throw new Error("nothing to press")
        }' "$@" >/dev/null
}

open_menu() {
    to_front
    press_button AXStandardWindow square.and.arrow.up 0
    sleep 2
}

pick_row() { press_button AXSystemDialog "" $(($1 - 1)) }

menu_rows() {
    osascript -l JavaScript -e '
        function run() {
            const menu = Application("System Events").processes.byName("ShotDev").windows().find((window) => window.subrole() === "AXSystemDialog")
            return menu ? menu.entireContents().filter((element) => { try { return element.role() === "AXButton" } catch (error) { return false } }).length : 0
        }'
}

launch() {
    open "$app" --args "$@"
    wait_for 20 pgrep -x ShotDev >/dev/null || { print -u2 "error: ShotDev didn't start"; exit 1 }
    sleep 3
    open -a "$app" "shot-dev://annotate?path=${capture// /%20}"
    wait_for 20 eval 'app_log | grep -q "Editor opened"' || { print -u2 "error: the editor didn't open"; exit 1 }
    sleep 3
    to_front
}

check() {
    if eval "$2"; then
        print "pass  $1"
    else
        print "FAIL  $1"
        failures=$((failures + 1))
    fi
}

newest_shared() { { find "$shared" -name '*.png' -exec stat -f '%m %N' {} + 2>/dev/null || true; } | sort -rn | head -1 | cut -d ' ' -f 2- }
shared_count() { { find "$shared" -name '*.png' 2>/dev/null || true; } | wc -l | tr -d ' ' }

send_with() {
    local name=$1 row=$2 before sent
    before=$(shared_count)
    open_menu
    pick_row "$row"
    sleep 8
    look "$name"
    sent=$(newest_shared)
    check "$name made one picture to send" "(( $(shared_count) == $before + 1 ))"
    if [[ -n $sent ]]; then
        cp "$sent" "$out/$name-sent.png"
        check "$name sends the capture's name" "[[ ${(q)sent:t} == 'Team lunch.png' ]]"
        check "$name sends the mark" "(( $(red_pixels "$sent") > 10000 ))"
    fi
    code 53
    sleep 1
    code 53
    osascript -e 'tell application "Mail" to quit saving no' >/dev/null 2>&1 &
    sleep 2
    pkill -x Mail || true
    pkill -x Messages || true
    sleep 2
    look "$name-closed"
}

finish() {
    look end
    app_log > "$out/app.log"
    /usr/bin/log show --style compact --start "$started_at" --predicate 'process == "ShotDev" AND (subsystem CONTAINS "shar" OR subsystem CONTAINS "Shar" OR messageType == error OR messageType == fault)' > "$out/sharing.log" || true
    pkill -x ShotDev || true
}
trap finish EXIT

prepare
swift - <<'SWIFT' || true
import AppKit
for name in [NSSharingService.Name.sendViaAirDrop, .composeMessage, .composeEmail] {
    let service = NSSharingService(named: name)
    print("ask", name.rawValue, service != nil, service?.canPerform(withItems: nil) ?? false, service?.canPerform(withItems: [NSImage(size: NSSize(width: 9, height: 9))]) ?? false, service?.canPerform(withItems: [URL(fileURLWithPath: "/System/Library/CoreServices/DefaultDesktop.heic")]) ?? false, service?.canPerform(withItems: [URL(fileURLWithPath: "/nowhere/missing.png")]) ?? false)
}
SWIFT
picture "$capture" 1200 800 225 228 232
picture "$mark" 200 200 230 20 20
before=$(shasum "$capture")
launch
osascript -e "set the clipboard to (read (POSIX file \"$mark\") as «class PNGf»)"
keys v "command down"
sleep 3
look editor

open_menu
look menu
check "the menu has all eight rows" "(( $(menu_rows) == 8 ))"
code 53
sleep 1

send_with airdrop 1
send_with messages 2
send_with email 3
send_with more 4

check "sharing left the capture's file alone" "[[ ${(q)before} == ${(q)$(shasum "$capture")} ]]"

open_menu
pick_row 5
sleep 5
look copy-path
path_copied=$(pbpaste)
check "Copy Path copies a file with the mark" "[[ -f ${(q)path_copied} ]] && (( $(red_pixels "$path_copied" 2>/dev/null || print 0) > 10000 ))"

pkill -x ShotDev
sleep 2
defaults write "$bundle_id" appearance -string dark
started_at=$(date '+%Y-%m-%d %H:%M:%S')
launch -AppleLanguages '(de)'
open_menu
look menu-dark-german
(( failures == 0 ))
