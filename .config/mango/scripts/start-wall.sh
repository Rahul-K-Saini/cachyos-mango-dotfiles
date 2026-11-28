#!/usr/bin/env bash
set -euo pipefail
WALL="$(cat /home/rahul/.config/mango/current-wallpaper 2>/dev/null || echo /home/rahul/.local/share/wallpapers/Nordic-mountain-wallpaper.jpg)"
exec swaybg -i "${WALL}" -m fill
