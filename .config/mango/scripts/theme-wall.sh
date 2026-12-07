#!/usr/bin/env bash
set -euo pipefail

WALL_DIR="/home/rahul/.local/share/wallpapers"
THUMB_DIR="${XDG_CACHE_HOME:-/home/rahul/.cache}/wallpaper-thumbs"
STATE_FILE="/home/rahul/.config/mango/current-wallpaper"
MODE="${1:-both}"

if pgrep -x fuzzel >/dev/null; then
  pkill -x fuzzel
  exit 0
fi

pick_wallpaper() {
  CHOSEN_REL="$(
    python3 - "${WALL_DIR}" "${THUMB_DIR}" <<'PY' | fuzzel --dmenu \
      --prompt='󰸉  ' \
      --placeholder='Pick a wallpaper…' \
      --width=56 \
      --lines=7 \
      --line-height=52 \
      --horizontal-pad=22 \
      --vertical-pad=16 \
      --inner-pad=10
import hashlib, os, pathlib, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

wall_dir = pathlib.Path(sys.argv[1])
thumb_dir = pathlib.Path(sys.argv[2])
thumb_dir.mkdir(parents=True, exist_ok=True)
exts = {".jpg", ".jpeg", ".png", ".webp"}

walls = sorted(
    p for p in wall_dir.rglob("*")
    if p.is_file() and p.suffix.lower() in exts
)
if not walls:
    sys.exit(0)

entries = []
to_gen = []
for w in walls:
    w_str = str(w)
    h = hashlib.sha1(w_str.encode("utf-8")).hexdigest()
    thumb = thumb_dir / f"{h}.png"
    entries.append((w.relative_to(wall_dir).as_posix(), w_str, str(thumb)))
    if not thumb.exists() or thumb.stat().st_mtime < w.stat().st_mtime:
        to_gen.append((w_str, str(thumb)))

def make_thumb(item):
    src, dst = item
    tmp = dst + ".tmp.png"
    res = subprocess.run(
        [
            "magick", f"{src}[0]",
            "-auto-orient",
            "-thumbnail", "128x128^",
            "-gravity", "center",
            "-extent", "128x128",
            "-strip",
            f"png:{tmp}",
        ],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    if res.returncode == 0 and os.path.exists(tmp):
        os.replace(tmp, dst)
    elif os.path.exists(tmp):
        os.unlink(tmp)

if to_gen:
    with ThreadPoolExecutor(max_workers=4) as pool:
        list(pool.map(make_thumb, to_gen))

out = sys.stdout.buffer
for rel, w_str, thumb in entries:
    icon = thumb if os.path.exists(thumb) else w_str
    out.write(f"{rel}\0icon\x1f{icon}\n".encode("utf-8"))
out.flush()
PY
  )"
  [[ -z "${CHOSEN_REL}" ]] && exit 0

  CHOSEN="${WALL_DIR}/${CHOSEN_REL}"
  printf '%s\n' "${CHOSEN}" >"${STATE_FILE}"

  pkill -x swaybg || true
  mmsg dispatch "spawn,/home/rahul/.config/mango/scripts/start-wall.sh keep" >/dev/null
}

pick_theme() {
  CHOICE="$(
    printf '%s\n' \
      "󰸉   Auto  ·  Match Current Wallpaper" \
      "󰌁   Black & Red  ·  Victoria Obsidian" \
      "󰄛   Catppuccin Mocha  ·  Pastel Dark" \
      "󰖔   Tokyo Night  ·  Deep Midnight" |
      fuzzel --dmenu \
        --prompt='󰏘  ' \
        --placeholder='Select color theme…' \
        --width=42 \
        --lines=4 \
        --line-height=36 \
        --horizontal-pad=24 \
        --vertical-pad=18 \
        --inner-pad=10
  )"
  [[ -z "${CHOICE}" ]] && exit 0

  case "${CHOICE}" in
  *Auto*) python3 /home/rahul/.config/mango/scripts/apply-theme.py auto ;;
  *Black*) python3 /home/rahul/.config/mango/scripts/apply-theme.py black-red ;;
  *Catppuccin*) python3 /home/rahul/.config/mango/scripts/apply-theme.py catppuccin ;;
  *Tokyo*) python3 /home/rahul/.config/mango/scripts/apply-theme.py tokyonight ;;
  esac
}

case "${MODE}" in
wall) pick_wallpaper ;;
theme) pick_theme ;;
both)
  pick_wallpaper
  pick_theme
  ;;
esac
