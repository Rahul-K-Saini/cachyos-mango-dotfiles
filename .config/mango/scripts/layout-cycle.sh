#!/usr/bin/env bash
set -euo pipefail

DIR="${1:-next}"

python3 - "${DIR}" <<'PY'
import json, subprocess, sys

direction = sys.argv[1]
layouts = [
    ("DW", "dwindle", "Dwindle"),
    ("T",  "tile",    "Tile"),
    ("S",  "scroller","Scroller"),
    ("M",  "monocle", "Monocle"),
    ("G",  "grid",    "Grid"),
]
symbols = [x[0] for x in layouts]

data = json.loads(subprocess.check_output(["mmsg", "get", "all-tags"], text=True))
cur = "DW"
for mon in data.get("all_tags", []):
    for tag in mon.get("tags", []):
        if tag.get("is_active"):
            cur = tag.get("layout", "DW")
            break

idx = symbols.index(cur) if cur in symbols else 0
step = -1 if direction == "prev" else 1
sym, name, label = layouts[(idx + step) % len(layouts)]

subprocess.run(["mmsg", "dispatch", f"setlayout,{name}"], check=True, stdout=subprocess.DEVNULL)
subprocess.run([
    "notify-send",
    "-h", "string:x-canonical-private-synchronous:mango-layout",
    "-t", "1200",
    "Layout", f"{sym} · {label}",
], check=False)
PY
