#!/bin/zsh
set -euo pipefail

if [[ $# -ne 1 || $1 != shot-dev://* ]]; then
    echo "Usage: $0 'shot-dev://<action>'" >&2
    exit 64
fi

running=("${(@f)$(pgrep -lf '/ShotDev.app/Contents/MacOS/ShotDev' | grep -v ' -frontend ' || true)}")
running=(${running:#})
case ${#running} in
0)
    echo "No ShotDev is running. Run it from Xcode first (the Shot scheme, ⌘R)." >&2
    exit 1
    ;;
1) ;;
*)
    echo "${#running} ShotDev copies are running, so the link could reach the wrong one. Stop all but one:" >&2
    printf '  %s\n' "${running[@]}" >&2
    exit 1
    ;;
esac

executable=${running[1]#* }
executable=${executable%% -*}
app=${executable%/Contents/MacOS/ShotDev}
open -a "$app" "$1"
echo "Sent $1 to $app"
