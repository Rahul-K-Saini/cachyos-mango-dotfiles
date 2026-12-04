#!/usr/bin/env bash
set -euo pipefail

status="$(playerctl status 2>/dev/null || true)"
[[ -z "${status}" || "${status}" == "Stopped" ]] && exit 0

player="$(playerctl metadata --format '{{playerName}}' 2>/dev/null || true)"
artist="$(playerctl metadata --format '{{artist}}' 2>/dev/null || true)"
title="$(playerctl metadata --format '{{title}}' 2>/dev/null || true)"
[[ -z "${title}" && -z "${artist}" ]] && exit 0

if [[ "${status}" == "Paused" ]]; then
    icon="󰏤"
else
    case "${player,,}" in
        *spotify*)             icon="󰓇" ;;
        *firefox*|*librewolf*) icon="󰈹" ;;
        *chromium*|*brave*)    icon="" ;;
        *)                     icon="▶" ;;
    esac
fi

if [[ -n "${artist}" && -n "${title}" ]]; then
    printf '%s %s - %s\n' "${icon}" "${artist}" "${title}"
else
    printf '%s %s\n' "${icon}" "${title:-${artist}}"
fi
