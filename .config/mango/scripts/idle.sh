#!/usr/bin/env bash
set -euo pipefail

if ! command -v swayidle >/dev/null 2>&1; then
    notify-send -u low "Idle daemon" "swayidle is not installed (run: sudo pacman -S swayidle)" 2>/dev/null || true
    exit 0
fi

# Ensure a single swayidle instance across config reloads
pkill -x swayidle 2>/dev/null || true

LOCK_CMD="/home/rahul/.config/mango/scripts/lock.sh"
DIM_CMD="command -v brightnessctl >/dev/null && brightnessctl -s >/dev/null && brightnessctl set 10% >/dev/null || true"
RESTORE_CMD="command -v brightnessctl >/dev/null && brightnessctl -r >/dev/null || true"

exec swayidle -w \
    timeout 150 "${DIM_CMD}" \
        resume "${RESTORE_CMD}" \
    timeout 300 "${LOCK_CMD}" \
    timeout 600 'systemctl suspend' \
    before-sleep "${LOCK_CMD}" \
    after-resume "${RESTORE_CMD}" \
    lock "${LOCK_CMD}"
