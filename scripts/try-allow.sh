#!/bin/bash
set -euo pipefail

if [ "${GITHUB_ACTIONS:-}" != true ]; then
    echo "error: this edits the Mac's privacy database, so it only runs on GitHub's throwaway runners." >&2
    exit 1
fi

system_database="/Library/Application Support/com.apple.TCC/TCC.db"
user_databases=("$HOME/Library/Application Support/com.apple.TCC/TCC.db")
if [ "$(sw_vers -productVersion | cut -d . -f 1)" -ge 27 ]; then
    user_databases=()
    while IFS= read -r database; do
        user_databases+=("$database")
    done < <(sudo find /private/var/containers/Data/ProtectedSystem -path '*/Data/Library/Application Support/com.apple.TCC/TCC.db' -type f)
fi
if [ "${#user_databases[@]}" -eq 0 ]; then
    echo "error: found no privacy database for this user." >&2
    exit 1
fi

allow() {
    sudo sqlite3 "$1" "INSERT OR REPLACE INTO access (service, client, client_type, auth_value, auth_reason, auth_version, indirect_object_identifier, flags, last_modified) VALUES ('$2', '$3', 1, 2, 4, 1, '$4', 0, $(date +%s));"
}

for client in /bin/zsh /bin/bash /bin/sh /usr/bin/osascript /usr/bin/make /Library/Developer/CommandLineTools/usr/bin/make /opt/hca/hosted-compute-agent /usr/local/opt/runner/provisioner/provisioner; do
    allow "$system_database" kTCCServiceAccessibility "$client" UNUSED
    for database in "${user_databases[@]}"; do
        allow "$database" kTCCServiceAppleEvents "$client" com.apple.systemevents
        allow "$database" kTCCServiceAppleEvents "$client" com.apple.finder
    done
done
echo "Allowed this runner's scripts to click through apps."
