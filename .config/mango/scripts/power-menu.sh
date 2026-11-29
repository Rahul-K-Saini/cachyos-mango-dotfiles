#!/usr/bin/env bash
set -euo pipefail

if pgrep -x wlogout >/dev/null; then
    pkill -x wlogout
    exit 0
fi

exec wlogout \
    --buttons-per-row 6 \
    --column-spacing 16 \
    --row-spacing 16 \
    --margin-top 340 \
    --margin-bottom 340 \
    --margin-left 120 \
    --margin-right 120 \
    --protocol layer-shell
