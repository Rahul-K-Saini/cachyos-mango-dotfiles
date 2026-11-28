#!/usr/bin/env bash
set -euo pipefail

WALL_DIR="/home/rahul/.local/share/wallpapers"
STATE_FILE="/home/rahul/.config/mango/current-wallpaper"
MODE="${1:-both}"

if pgrep -x fuzzel >/dev/null; then
    pkill -x fuzzel
    exit 0
fi

pick_wallpaper() {
    mapfile -t WALLS < <(find "${WALL_DIR}" -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) | sort)
    [[ ${#WALLS[@]} -eq 0 ]] && exit 0

    CHOSEN_REL="$(
        for w in "${WALLS[@]}"; do
            rel="${w#${WALL_DIR}/}"
            printf '%s\0icon\x1f%s\n' "${rel}" "${w}"
        done | fuzzel --dmenu \
            --prompt='󰸉  ' \
            --placeholder='Pick a wallpaper…' \
            --width=48 \
            --lines=7 \
            --line-height=52 \
            --horizontal-pad=22 \
            --vertical-pad=16 \
            --inner-pad=10
    )"
    [[ -z "${CHOSEN_REL}" ]] && exit 0

    CHOSEN="${WALL_DIR}/${CHOSEN_REL}"
    printf '%s\n' "${CHOSEN}" > "${STATE_FILE}"

    pkill -x swaybg || true
    mmsg dispatch "spawn,/home/rahul/.config/mango/scripts/start-wall.sh keep" >/dev/null
}

pick_theme() {
    CHOICE="$(
        printf '%s\n' \
            "󰸉   Auto  ·  Match Current Wallpaper" \
            "󰌁   Black & Red  ·  Victoria Obsidian" \
            "󰄛   Catppuccin Mocha  ·  Pastel Dark" \
            "󰖔   Tokyo Night  ·  Deep Midnight" | \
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
        *Auto*)       python3 /home/rahul/.config/mango/scripts/apply-theme.py auto ;;
        *Black*)      python3 /home/rahul/.config/mango/scripts/apply-theme.py black-red ;;
        *Catppuccin*) python3 /home/rahul/.config/mango/scripts/apply-theme.py catppuccin ;;
        *Tokyo*)      python3 /home/rahul/.config/mango/scripts/apply-theme.py tokyonight ;;
    esac
}

case "${MODE}" in
    wall)  pick_wallpaper ;;
    theme) pick_theme ;;
    both)  pick_wallpaper; pick_theme ;;
esac
