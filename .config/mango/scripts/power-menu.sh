#!/usr/bin/env bash
set -euo pipefail

if pgrep -x wlogout >/dev/null; then
  pkill -x wlogout
  exit 0
fi

# Detect active monitor dimensions (fallback 1920x1080) so the right-side panel stays proportional
read -r MON_W MON_H < <(
  mmsg get all-monitors 2>/dev/null | python3 -c '
import json, sys
try:
    mons = json.loads(sys.stdin.read()).get("monitors", [])
    m = next((x for x in mons if x.get("active")), mons[0] if mons else {})
    print(int(m.get("width", 1920)), int(m.get("height", 1080)))
except Exception:
    print(1920, 1080)
'
)

PANEL_W=820
PANEL_H=110
TOP_GAP=48
MARGIN_H=$(((MON_W - PANEL_W) / 2))
((MARGIN_H < 16)) && MARGIN_H=16
MARGIN_BOTTOM=$((MON_H - TOP_GAP - PANEL_H))
((MARGIN_BOTTOM < 16)) && MARGIN_BOTTOM=16

exec wlogout \
  --buttons-per-row 6 \
  --column-spacing 10 \
  --row-spacing 0 \
  --margin-top "${TOP_GAP}" \
  --margin-bottom "${MARGIN_BOTTOM}" \
  --margin-left "${MARGIN_H}" \
  --margin-right "${MARGIN_H}" \
  --protocol layer-shell
