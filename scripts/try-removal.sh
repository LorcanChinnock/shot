#!/bin/zsh
set -uo pipefail
cd "$(dirname "$0")/.."
[[ ${GITHUB_ACTIONS:-} == true ]] || { print -u2 "error: this removes the apps you use, so it only runs on GitHub's throwaway runners."; exit 1 }
out=$PWD/build/removal
mkdir -p "$out"
failed=0
shots=0

check() {
    local name=$1; shift
    if "$@"; then print "pass  $app: $name"; else print "FAIL  $app: $name"; failed=$((failed + 1)); fi
    look
}
look() { shots=$((shots + 1)); screencapture -x "$out/$app-$(printf %02d $shots).png" || true }
wait_for() {
    local deadline=$((SECONDS + $1)); shift
    while (( SECONDS < deadline )); do "$@" && return 0; sleep 1; done
    return 1
}
control() {
    osascript -l JavaScript -e '
        function run(argv) {
            for (const window of Application("System Events").processes.byName(argv[0]).windows()) {
                for (const element of window.entireContents()) {
                    try {
                        if (element.role() === argv[1] && [element.name(), element.description()].some((text) => text === argv[2])) {
                            if (argv[3] === "press") element.actions.byName("AXPress").perform()
                            return String(element.value())
                        }
                    } catch (error) {}
                }
            }
            throw new Error("no " + argv[1] + " named " + argv[2])
        }' "$@" 2>/dev/null
}
tree() {
    osascript -l JavaScript -e '
        function run(argv) {
            const lines = []
            for (const window of Application("System Events").processes.byName(argv[0]).windows()) {
                lines.push("WINDOW " + window.name())
                for (const element of window.entireContents()) {
                    try { lines.push([element.role(), element.name(), element.description(), element.value()].join(" | ")) } catch (error) {}
                }
            }
            return lines.join("\n")
        }' "$1" 2>&1 | head -150
}
running() { pgrep -x "$app" >/dev/null }
gone() { ! running }
press_open() {
    control CoreServicesUIAgent AXButton Open press >/dev/null
}
login_item() {
    sudo sfltool dumpbtm 2>/dev/null | awk -v id="$id" '/Disposition:/ { d = $0 } /^ *Identifier:/ && $NF ~ "[.]" id "$" { print d }' | tail -1
}
login_is() { [[ $(login_item) == *"[$1,"* ]] }
switch_is() { [[ $(control "$app" AXCheckBox "$toggle" read) == "$1" ]] }
set_login() {
    control "$app" AXCheckBox "$toggle" press >/dev/null || return 1
    wait_for 10 switch_is "$1" && wait_for 10 login_is "$2"
}
general() {
    if [[ $app == Shot ]]; then
        open "shot://settings?section=general"
    else
        open /Applications/Warble.app
        wait_for 15 control Warble AXButton General press >/dev/null
    fi
    sleep 3
    wait_for 15 has_switch
}
has_switch() { [[ -n $(control "$app" AXCheckBox "$toggle" read) ]] }
quit_from_menu() {
    osascript -e "tell application \"System Events\" to tell process \"$app\"
        set bar to last menu bar
        ignoring application responses
            click menu bar item 1 of bar
        end ignoring
    end tell" 2>&1
    sleep 2
    look
    osascript -e "tell application \"System Events\" to tell process \"$app\" to click menu item \"Quit $app\" of menu 1 of menu bar item 1 of last menu bar" 2>&1
    wait_for 15 gone
}
trash() {
    osascript -e "tell application \"Finder\" to delete (POSIX file \"$1\" as alias)" >/dev/null
}
leftovers() { sudo find "$HOME/Library" /Library /usr/local/bin "$(getconf DARWIN_USER_TEMP_DIR)" "$(getconf DARWIN_USER_CACHE_DIR)" \( -iname "*lorcan*" -o -name "$app" \) 2>/dev/null | sort }
clear_as_the_guide_says() {
    local folder item
    for folder in "Application Support" Preferences Caches HTTPStorages; do
        for item in "$HOME/Library/$folder/$id"(N) "$HOME/Library/$folder/$id".*(N); do
            print "  trashing $item"
            trash "$item"
        done
    done
}
nothing_in_those_folders() {
    ! ls -d "$HOME/Library/"{"Application Support",Preferences,Caches,HTTPStorages}/*"$id"* 2>/dev/null
}

try() {
    app=$1 id=$2 toggle=$3
    print "== $app on macOS $(sw_vers -productVersion)"
    curl -fsSL "https://github.com/LorcanChinnock/${app:l}/releases/latest/download/$app.dmg" -o "$HOME/Downloads/$app.dmg"
    xattr -w com.apple.quarantine "0081;$(printf %x $(date +%s));Safari;$(uuidgen)" "$HOME/Downloads/$app.dmg"
    open "$HOME/Downloads/$app.dmg"
    check "the disk image opens" wait_for 60 test -d "/Volumes/$app/$app.app"
    osascript -e "tell application \"Finder\" to duplicate (POSIX file \"/Volumes/$app/$app.app\" as alias) to (POSIX file \"/Applications/\" as alias)" >/dev/null
    check "it copies to Applications" test -d "/Applications/$app.app"
    print "  quarantine: $(xattr -p com.apple.quarantine "/Applications/$app.app" 2>&1)"
    open "/Applications/$app.app" &
    sleep 8
    look
    tree CoreServicesUIAgent > "$out/$app-gatekeeper.txt"
    check "macOS asks once, with an Open button" wait_for 20 press_open
    check "it runs" wait_for 30 running
    sleep 5
    osascript -e "tell application id \"$id\" to quit"
    wait_for 15 gone
    defaults write "$id" SUHasLaunchedBefore -bool true
    defaults write "$id" SUEnableAutomaticChecks -bool true
    open "/Applications/$app.app"
    wait_for 30 running
    sleep 15
    if [[ $app == Shot ]]; then
        mkdir -p "$HOME/Pictures/look"
        screencapture -x "$HOME/Pictures/look/a.png"
        open "shot://annotate?path=$HOME/Pictures/look/a.png"
        sleep 4
    fi
    check "Settings has $toggle" general
    tree "$app" > "$out/$app-settings.txt"
    if switch_is 0; then check "$toggle turns on" set_login 1 enabled; fi
    check "step 1: $toggle turns off" set_login 0 disabled
    check "step 2: Quit $app in the menu bar menu quits it" quit_from_menu
    trash "/Applications/$app.app"
    check "step 3: it moves to the Trash" test ! -e "/Applications/$app.app"
    print "-- left after uninstalling"; leftovers
    print "  login item: $(login_item)"
    open "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"
    sleep 6
    look
    killall "System Settings" 2>/dev/null
    clear_as_the_guide_says
    sleep 3
    check "the guide's folders are clear" nothing_in_those_folders
    print "-- left after clearing"; leftovers
    hdiutil detach "/Volumes/$app" -quiet || true
}

scripts/try-allow.sh
scripts/ci-allow-screen-recording.sh com.lorcanwashere.Shot
sudo killall tccd 2>/dev/null
try Shot com.lorcanwashere.Shot "Open Shot at login"
try Warble com.lorcanwashere.Warble "Open at login"
print "$failed failed"
(( failed == 0 ))
