#!/usr/bin/env bash
set -euo pipefail

vol="$(wpctl get-volume @DEFAULT_AUDIO_SOURCE@ 2>/dev/null || true)"
if [[ "${vol}" == *MUTED* ]]; then
    printf '󰍭\n'
else
    printf '󰍬\n'
fi
