#!/usr/bin/env bash
set -euo pipefail

APPLY_FONT="/home/rahul/.config/mango/scripts/apply-font.py"

if pgrep -x fuzzel >/dev/null; then
  pkill -x fuzzel
  exit 0
fi

mapfile -t KEYS < <(python3 "${APPLY_FONT}" --keys)
[[ ${#KEYS[@]} -eq 0 ]] && exit 0

IDX="$(
  python3 "${APPLY_FONT}" --menu |
    fuzzel --dmenu \
      --index \
      --prompt='󰛖  ' \
      --placeholder='Select system font…' \
      --width=48 \
      --lines="${#KEYS[@]}" \
      --line-height=36 \
      --horizontal-pad=24 \
      --vertical-pad=18 \
      --inner-pad=10 || true
)"
[[ -z "${IDX}" ]] && exit 0

python3 "${APPLY_FONT}" "${KEYS[$IDX]}"
