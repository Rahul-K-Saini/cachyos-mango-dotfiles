#!/usr/bin/env bash
set -euo pipefail

DIR="${1:-next}"

python3 - "${DIR}" <<'PY'
import fcntl, json, os, subprocess, sys

direction = sys.argv[1]
layouts = [
    ("DW", "dwindle", "Dwindle"),
    ("T",  "tile",    "Tile"),
    ("S",  "scroller","Scroller"),
    ("M",  "monocle", "Monocle"),
    ("G",  "grid",    "Grid"),
]
symbols = [x[0] for x in layouts]

lock_path = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "mango-layout-cycle.lock")
with open(lock_path, "w") as lock_fp:
    fcntl.flock(lock_fp, fcntl.LOCK_EX)

    data = json.loads(subprocess.check_output(["mmsg", "get", "all-monitors"], text=True))
    monitors = data.get("monitors", [])
    if not monitors:
        sys.exit(1)

    mon = next((m for m in monitors if m.get("active")), monitors[0])
    cur = mon.get("layout_symbol") or next(
        (t.get("layout") for t in mon.get("tags", []) if t.get("is_active")), "DW"
    )

    step = -1 if direction == "prev" else 1
    if cur in symbols:
        target_idx = (symbols.index(cur) + step) % len(layouts)
    else:
        target_idx = 0 if step > 0 else -1

    sym, name, label = layouts[target_idx]

    subprocess.run(["mmsg", "dispatch", f"setlayout,{name}"], check=True, stdout=subprocess.DEVNULL)
    subprocess.run([
        "notify-send",
        "-h", "string:x-canonical-private-synchronous:mango-layout",
        "-t", "1200",
        "Layout", f"{sym} · {label}",
    ], check=False)
PY
