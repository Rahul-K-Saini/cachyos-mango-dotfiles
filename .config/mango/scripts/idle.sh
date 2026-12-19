#!/usr/bin/env bash
set -euo pipefail

SELF="/home/rahul/.config/mango/scripts/idle.sh"
LOCK_CMD="/home/rahul/.config/mango/scripts/lock.sh --daemon"
INHIBIT_FILE="/tmp/mango-idle-inhibit"

# Returns 0 if idle actions (dim/lock/suspend) should be skipped
is_inhibited() {
    # 1. Manual caffeine / inhibit file
    [[ -e "${INHIBIT_FILE}" ]] && return 0

    # 2. Active game runtimes (Steam reaper, Proton/Wine, gamescope, common emulators)
    if pgrep -x 'gamescope|wineserver|wine-preloader|wine64-preloader|reaper|retroarch|rpcs3|pcsx2|dolphin-emu|cemu|ryujinx|yuzu' >/dev/null 2>&1; then
        return 0
    fi

    # 3. Any process actively holding a gamepad/joystick device open
    local js_devs=(/dev/input/js*)
    if [[ -e "${js_devs[0]}" ]] && command -v fuser >/dev/null 2>&1; then
        if fuser /dev/input/js* >/dev/null 2>&1; then
            return 0
        fi
    fi

    # 4. Active audio playback + fullscreen window (native games & fullscreen video)
    if command -v pactl >/dev/null 2>&1 && pactl list sink-inputs 2>/dev/null | grep -q 'Corked: no'; then
        if command -v mmsg >/dev/null 2>&1 && mmsg get all-clients 2>/dev/null | grep -qi '"fullscreen"[[:space:]]*:[[:space:]]*true'; then
            return 0
        fi
    fi

    return 1
}

dim_screen() {
    is_inhibited && exit 0
    command -v brightnessctl >/dev/null 2>&1 || exit 0
    brightnessctl -s >/dev/null 2>&1 || true
    brightnessctl set 10% >/dev/null 2>&1 || true
}

restore_screen() {
    command -v brightnessctl >/dev/null 2>&1 || exit 0
    brightnessctl -r >/dev/null 2>&1 || true
}

lock_screen() {
    is_inhibited && exit 0
    ${LOCK_CMD}
}

suspend_system() {
    is_inhibited && exit 0
    systemctl suspend
}

case "${1:-}" in
    --dim)
        dim_screen
        exit 0
        ;;
    --restore)
        restore_screen
        exit 0
        ;;
    --lock)
        lock_screen
        exit 0
        ;;
    --suspend)
        suspend_system
        exit 0
        ;;
    --status)
        if is_inhibited; then
            echo "inhibited"
        else
            echo "active"
        fi
        exit 0
        ;;
esac

if ! command -v swayidle >/dev/null 2>&1; then
    notify-send -u low "Idle daemon" "swayidle is not installed (run: sudo pacman -S swayidle)" 2>/dev/null || true
    exit 0
fi

# Ensure a single swayidle instance across config reloads
pkill -x swayidle 2>/dev/null || true

exec swayidle -w \
    timeout 150 "${SELF} --dim" \
        resume "${SELF} --restore" \
    timeout 300 "${SELF} --lock" \
    timeout 600 "${SELF} --suspend" \
    before-sleep "${LOCK_CMD}" \
    after-resume "${SELF} --restore" \
    lock "${LOCK_CMD}"
