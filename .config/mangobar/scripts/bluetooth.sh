#!/usr/bin/env bash
set -euo pipefail

if [[ "${1:-}" == "--toggle" ]]; then
    if bluetoothctl show 2>/dev/null | grep -q 'Powered: yes'; then
        bluetoothctl power off >/dev/null 2>&1 || true
        notify-send -t 1500 "Bluetooth" "Powered off" 2>/dev/null || true
    else
        bluetoothctl power on >/dev/null 2>&1 || true
        notify-send -t 1500 "Bluetooth" "Powered on" 2>/dev/null || true
    fi
    pkill -RTMIN+2 mangobar 2>/dev/null || true
    exit 0
fi

if ! bluetoothctl show 2>/dev/null | grep -q 'Powered: yes'; then
    printf '󰂲\n'
elif bluetoothctl devices Connected 2>/dev/null | grep -q '^Device '; then
    printf '󰂱\n'
else
    printf '󰂯\n'
fi
