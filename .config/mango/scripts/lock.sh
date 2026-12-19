#!/usr/bin/env bash
set -euo pipefail

# Lock screen via hyprlock (sync wallpaper first).
# Usage:
#   lock.sh           -> run hyprlock in foreground (interactive keybind)
#   lock.sh --daemon  -> start hyprlock in background and return once active (for swayidle)

LOCK_FILE="/tmp/mango-lock.lock"
exec 9>"${LOCK_FILE}"
if ! flock -n 9; then
    exit 0
fi

if pgrep -x hyprlock >/dev/null 2>&1; then
    exit 0
fi

STATE_FILE="/home/rahul/.config/mango/current-wallpaper"
HYPRLOCK_CONF="/home/rahul/.config/hypr/hyprlock.conf"

if [[ -s "${STATE_FILE}" && -f "${HYPRLOCK_CONF}" ]]; then
    WALL="$(head -n 1 "${STATE_FILE}")"
    if [[ -f "${WALL}" ]]; then
        python3 - "${HYPRLOCK_CONF}" "${WALL}" <<'PY'
import pathlib, re, sys
cfg = pathlib.Path(sys.argv[1])
wall = sys.argv[2]
text = cfg.read_text(encoding="utf-8")
updated = re.sub(r"^(\s*path\s*=\s*).*$", lambda m: f"{m.group(1)}{wall}", text, count=1, flags=re.M)
if updated != text:
    cfg.write_text(updated, encoding="utf-8")
PY
    fi
fi

if [[ "${1:-}" == "--daemon" ]]; then
    # Detach hyprlock so swayidle -w never blocks and queues up repeat locks
    nohup hyprlock >/dev/null 2>&1 </dev/null 9>&- &
    # Give hyprlock a moment to grab the lock surface before suspend proceeds
    for _ in 1 2 3 4 5; do
        pgrep -x hyprlock >/dev/null 2>&1 && break
        sleep 0.1
    done
    sleep 0.2
    exit 0
fi

exec hyprlock
