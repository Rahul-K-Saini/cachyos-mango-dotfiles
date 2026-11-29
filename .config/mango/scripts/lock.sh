#!/usr/bin/env bash
set -euo pipefail

if pgrep -x hyprlock >/dev/null; then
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

exec hyprlock
