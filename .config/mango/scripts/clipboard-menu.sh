#!/usr/bin/env bash
set -euo pipefail

if pgrep -x fuzzel >/dev/null; then
    pkill -x fuzzel
    exit 0
fi

ENTRIES="$(cliphist list)"
if [[ -z "${ENTRIES}" ]]; then
    notify-send -t 1500 "Clipboard" "History is empty"
    exit 0
fi

CHOICE="$(
    {
        printf '%s\n' "${ENTRIES}"
        printf '󰃢  Clear Clipboard History\n'
    } | fuzzel --dmenu \
        --prompt='󰅌  ' \
        --placeholder='Search clipboard…' \
        --width=56 \
        --lines=10 \
        --line-height=28 \
        --horizontal-pad=22 \
        --vertical-pad=16 \
        --inner-pad=10
)"

[[ -z "${CHOICE}" ]] && exit 0

if [[ "${CHOICE}" == "󰃢  Clear Clipboard History" ]]; then
    cliphist wipe
    notify-send -t 1500 "Clipboard" "History cleared"
else
    printf '%s\n' "${CHOICE}" | cliphist decode | wl-copy
    notify-send -t 1200 "Clipboard" "Copied to clipboard"
fi
