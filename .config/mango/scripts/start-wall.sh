#!/usr/bin/env bash
set -euo pipefail

WALL_DIR="/home/rahul/.local/share/wallpapers"
STATE_FILE="/home/rahul/.config/mango/current-wallpaper"
MODE="${1:-random}"

if [[ "${MODE}" == "keep" && -s "${STATE_FILE}" ]]; then
    WALL="$(cat "${STATE_FILE}")"
else
    PREV="$(cat "${STATE_FILE}" 2>/dev/null || true)"
    WALL="$(find "${WALL_DIR}" -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) | grep -Fxv "${PREV}" | shuf -n 1 || true)"
    if [[ -z "${WALL}" ]]; then
        WALL="${PREV:-/home/rahul/.local/share/wallpapers/Nordic-mountain-wallpaper.jpg}"
    fi
    printf '%s\n' "${WALL}" > "${STATE_FILE}"
fi

exec swaybg -i "${WALL}" -m fill
