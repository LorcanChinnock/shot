#!/bin/bash
set -euo pipefail

if [ "${GITHUB_ACTIONS:-}" != true ]; then
    echo "error: this edits the Mac's privacy database, so it only runs on GitHub's throwaway runners." >&2
    exit 1
fi

bundle_id="${1:?usage: scripts/ci-allow-screen-recording.sh bundle-id}"
database="/Library/Application Support/com.apple.TCC/TCC.db"
sudo sqlite3 "$database" "INSERT OR REPLACE INTO access (service, client, client_type, auth_value, auth_reason, auth_version, indirect_object_identifier, flags, last_modified) VALUES ('kTCCServiceScreenCapture', '$bundle_id', 0, 2, 4, 1, 'UNUSED', 0, $(date +%s));"
echo "Allowed Screen Recording for $bundle_id."
