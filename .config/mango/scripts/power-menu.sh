#!/usr/bin/env bash
set -euo pipefail

if pgrep -x wlogout >/dev/null; then
    pkill -x wlogout
    exit 0
fi

exec wlogout \
    --buttons-per-row 5 \
    --column-spacing 16 \
    --row-spacing 16 \
    --margin-top 340 \
    --margin-bottom 340 \
    --margin-left 180 \
    --margin-right 180 \
    --protocol layer-shell
