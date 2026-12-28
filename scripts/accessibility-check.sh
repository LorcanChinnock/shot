#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")/.."

if [[ ${GITHUB_ACTIONS:-} != true ]]; then
    print -u2 "error: this edits the Mac's privacy database, so it only runs on GitHub's throwaway runners."
    exit 1
fi

app=${1:-build/DerivedData/Build/Products/Debug/ShotDev.app}
app=${app:A}
out=${ACCESSIBILITY_OUTPUT:-build/accessibility}
bundle_id=com.lorcanwashere.Shot.dev
system_database="/Library/Application Support/com.apple.TCC/TCC.db"
mkdir -p "$out"
out=${out:A}
started_at=$(date '+%Y-%m-%d %H:%M:%S')

user_database() {
    if (( $(sw_vers -productVersion | cut -d . -f 1) < 27 )); then
        print -r -- "$HOME/Library/Application Support/com.apple.TCC/TCC.db"
    else
        sudo find /private/var/containers/Data/ProtectedSystem -path '*/Data/Library/Application Support/com.apple.TCC/TCC.db' -type f | head -1
    fi
}

allow() {
    sudo sqlite3 "$1" "INSERT OR REPLACE INTO access (service, client, client_type, auth_value, auth_reason, auth_version, csreq, indirect_object_identifier, flags, last_modified) VALUES ('$2', '$3', $4, 2, 4, 1, ${6:-NULL}, '$5', 0, $(date +%s));"
}

other_signature() {
    csreq -r- -b "$out/other.csreq" <<< "identifier \"$bundle_id\" and cdhash H\"0000000000000000000000000000000000000001\""
    print -r -- "X'$(xxd -p "$out/other.csreq" | tr -d '\n')'"
}

prepare() {
    local user client
    user=$(user_database)
    scripts/ci-allow-screen-recording.sh "$bundle_id"
    allow "$user" kTCCServiceMicrophone "$bundle_id" 0 UNUSED
    allow "$user" kTCCServiceCamera "$bundle_id" 0 UNUSED
    for client in /bin/zsh /bin/bash /usr/bin/osascript /opt/hca/hosted-compute-agent /usr/local/opt/runner/provisioner/provisioner; do
        allow "$system_database" kTCCServiceAccessibility "$client" 1 UNUSED
        allow "$user" kTCCServiceAppleEvents "$client" 1 com.apple.systemevents
    done
    allow "$system_database" kTCCServiceAccessibility "$bundle_id" 0 UNUSED "$(other_signature)"
    sudo killall tccd 2>/dev/null || true
    defaults write "$bundle_id" SUHasLaunchedBefore -bool true
    defaults write "$bundle_id" onboarding -string done
}

entry() {
    sudo sqlite3 "$system_database" "SELECT auth_value, hex(csreq) FROM access WHERE service = 'kTCCServiceAccessibility' AND client = '$bundle_id';"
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

controls() {
    osascript -l JavaScript -e '
        function run(argv) {
            const process = Application("System Events").processes.byName(argv[0])
            const lines = []
            for (const window of process.windows()) {
                for (const element of window.entireContents()) {
                    const line = []
                    for (const read of [() => element.role(), () => element.attributes.byName("AXIdentifier").value(), () => element.name(), () => element.description(), () => element.value(), () => element.position().join(",")]) {
                        try { const found = read(); line.push(found === null || found === undefined ? "" : String(found)) } catch (error) { line.push("?") }
                    }
                    lines.push(line.join("\t"))
                }
            }
            return lines.join("\n")
        }' "$1"
}

look() {
    local process
    screencapture -x "$out/$1.png" || true
    {
        print "stored entry: $(entry)"
        for process in ShotDev universalAccessAuthWarn "System Settings" SecurityAgent; do
            print "== $process"
            controls "$process" 2>&1 || true
        done
    } > "$out/$1.txt"
}

press_beside() {
    osascript -l JavaScript -e '
        function run(argv) {
            const process = Application("System Events").processes.byName(argv[0])
            for (const window of process.windows()) {
                const elements = window.entireContents()
                const read = (get) => { try { return get() } catch (error) { return undefined } }
                const label = elements.find((element) => [read(() => element.value()), read(() => element.name())].includes(argv[1]))
                if (!label) continue
                const top = label.position()[1]
                const beside = elements
                    .filter((element) => argv[2].split("|").includes(read(() => element.role())))
                    .map((element) => ({ element, away: Math.abs(element.position()[1] - top) }))
                    .sort((a, b) => a.away - b.away)[0]
                if (beside && beside.away < 40) {
                    beside.element.actions.byName("AXPress").perform()
                    return "pressed the control beside " + argv[1]
                }
            }
            throw new Error("nothing to press beside " + argv[1])
        }' "$@"
}

press_named() {
    osascript -l JavaScript -e '
        function run(argv) {
            const process = Application("System Events").processes.byName(argv[0])
            for (const window of process.windows()) {
                for (const element of window.entireContents()) {
                    try {
                        if (element.role() === "AXButton" && element.name() === argv[1]) {
                            element.actions.byName("AXPress").perform()
                            return "pressed " + argv[1]
                        }
                    } catch (error) {}
                }
            }
            throw new Error("no button named " + argv[1])
        }' "$@"
}

entry_is_gone() { [[ -z $(entry) || $(entry) == 0* ]] }
entry_is_on() { [[ $(entry) == 2* ]] }

trap 'look end; pkill -x ShotDev || true; /usr/bin/log show --style compact --start "$started_at" --predicate "process == \"tccutil\" OR subsystem == \"$bundle_id\" OR (process == \"tccd\" AND eventMessage CONTAINS \"$bundle_id\")" > "$out/log.txt" || true' EXIT

prepare
open "$app"
wait_for 20 pgrep -x ShotDev >/dev/null
sleep 3
open -a "$app" 'shot-dev://settings?section=about'
sleep 5
look 1-stale-entry
press_beside ShotDev Accessibility AXButton
wait_for 20 entry_is_gone && print "pass  the stale entry was cleared"
sleep 5
look 2-after-allow
press_named universalAccessAuthWarn "Open System Settings"
sleep 8
look 3-system-settings
press_beside "System Settings" ShotDev "AXCheckBox|AXSwitch"
sleep 5
look 4-switched-on
wait_for 10 entry_is_on && print "pass  the new permission was turned on"
