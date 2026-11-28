#!/usr/bin/env bash
set -euo pipefail

if pgrep -x fuzzel >/dev/null; then
    pkill -x fuzzel
    exit 0
fi

STATE="$(nmcli -fields WIFI g | tail -n1 | tr -d ' ')"
if [[ "${STATE}" == "enabled" ]]; then
    TOGGLE="󰤭  Disable Wi-Fi"
    NETWORKS="$(nmcli --fields "IN-USE,SECURITY,SSID" device wifi list --rescan no | tail -n +2 | awk 'NF' | head -n 12)"
    LIST="${TOGGLE}\n${NETWORKS}"
else
    LIST="󰤨  Enable Wi-Fi"
fi

CHOICE="$(printf '%b\n' "${LIST}" | fuzzel --dmenu --lines 10 --width 34 --prompt '󰤨 Wi-Fi ❯ ')"
[[ -z "${CHOICE}" ]] && exit 0

if [[ "${CHOICE}" == *"Disable Wi-Fi"* ]]; then
    nmcli radio wifi off
    notify-send -t 1800 "Wi-Fi" "Disabled"
elif [[ "${CHOICE}" == *"Enable Wi-Fi"* ]]; then
    nmcli radio wifi on
    notify-send -t 1800 "Wi-Fi" "Enabled"
else
    SSID="$(echo "${CHOICE}" | sed 's/^\*//; s/^[[:space:]]*//' | awk '{$1=""; sub(/^[[:space:]]+/, ""); print}')"
    if nmcli device wifi connect "${SSID}" 2>/dev/null; then
        notify-send -t 2000 "Wi-Fi" "Connected to ${SSID}"
    else
        PASS="$(fuzzel --dmenu --password --lines 0 --width 28 --prompt "Password (${SSID}) ❯ ")"
        [[ -n "${PASS}" ]] && nmcli device wifi connect "${SSID}" password "${PASS}" && notify-send -t 2000 "Wi-Fi" "Connected to ${SSID}"
    fi
fi
