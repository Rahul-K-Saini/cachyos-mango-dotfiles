#!/usr/bin/env bash
set -euo pipefail

python3 -u - <<'PY'
import json, subprocess

LABELS = {
    "DW": "Dwindle",
    "T": "Tile",
    "S": "Scroller",
    "M": "Monocle",
    "G": "Grid",
    "K": "Deck",
    "CT": "Center Tile",
    "RT": "Right Tile",
    "F": "Fair",
    "VT": "Vert Tile",
    "VS": "Vert Scroller",
    "VG": "Vert Grid",
    "VK": "Vert Deck",
    "VF": "Vert Fair",
}

def emit(line):
    try:
        data = json.loads(line)
    except Exception:
        return
    tags_groups = data.get("all_tags") or ([data] if "tags" in data else [])
    for mon in tags_groups:
        for tag in mon.get("tags", []):
            if tag.get("is_active"):
                sym = tag.get("layout", "?")
                name = LABELS.get(sym, sym)
                print(json.dumps({"text": f"󰕰 {sym}", "tooltip": f"Layout: {name} (L-click: next, R-click: prev)"}), flush=True)
                return

# Emit initial state immediately
try:
    emit(subprocess.check_output(["mmsg", "get", "all-tags"], text=True))
except Exception:
    print(json.dumps({"text": "󰕰 ?"}), flush=True)

# Stream live layout & workspace changes with zero polling
proc = subprocess.Popen(["mmsg", "watch", "all-tags"], stdout=subprocess.PIPE, text=True)
for line in proc.stdout:
    emit(line)
PY
