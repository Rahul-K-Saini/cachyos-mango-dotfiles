#!/usr/bin/env bash
set -euo pipefail

python3 -u - <<'PY'
import json, os, subprocess, time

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

output_name = os.environ.get("WAYBAR_OUTPUT_NAME", "")
last_payload = None

def emit(line):
    global last_payload
    try:
        data = json.loads(line)
    except Exception:
        return
    monitors = data.get("monitors") or []
    if not monitors:
        return
    mon = next((m for m in monitors if output_name and m.get("name") == output_name), None)
    if mon is None:
        mon = next((m for m in monitors if m.get("active")), monitors[0])
    sym = mon.get("layout_symbol") or next(
        (t.get("layout") for t in mon.get("tags", []) if t.get("is_active")), "?"
    )
    name = LABELS.get(sym, sym)
    payload = json.dumps({
        "text": f"󰕰 {sym}",
        "tooltip": f"Layout: {name} (L-click: next, R-click: prev)",
    })
    if payload != last_payload:
        print(payload, flush=True)
        last_payload = payload

while True:
    proc = None
    try:
        proc = subprocess.Popen(["mmsg", "watch", "all-monitors"], stdout=subprocess.PIPE, text=True)
        assert proc.stdout is not None
        for line in proc.stdout:
            emit(line)
        proc.wait()
    except Exception:
        if last_payload is None:
            print(json.dumps({"text": "󰕰 ?"}), flush=True)
    finally:
        if proc is not None and proc.poll() is None:
            proc.terminate()
    time.sleep(1)
PY
