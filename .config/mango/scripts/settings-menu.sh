#!/usr/bin/env bash
set -euo pipefail

CONFIG_CONF="/home/rahul/.config/mango/config.conf"
WALL_STATE="/home/rahul/.config/mango/current-wallpaper"

MODE="${1:-}"
if [[ "${MODE}" == "--open" ]]; then
    for _ in 1 2 3 4 5 6; do
        pgrep -x fuzzel >/dev/null || break
        sleep 0.05
    done
elif [[ "${MODE}" != "--print" ]]; then
    if pgrep -x fuzzel >/dev/null; then
        pkill -x fuzzel
        exit 0
    fi
fi

fuzzel_menu() {
    local prompt="$1" placeholder="$2" lines="$3"
    shift 3
    fuzzel --dmenu \
        --prompt="${prompt}" \
        --placeholder="${placeholder}" \
        --lines="${lines}" \
        --horizontal-pad=22 \
        --vertical-pad=16 \
        --inner-pad=10 \
        "$@"
}

wifi_status() {
    local type state conn wifi="" eth=""
    while IFS=: read -r type state conn; do
        [[ "${state}" == "connected" ]] || continue
        [[ "${type}" == "wifi" && -z "${wifi}" ]] && wifi="${conn}"
        [[ "${type}" == "ethernet" ]] && eth=1
    done < <(nmcli -t -f TYPE,STATE,CONNECTION device 2>/dev/null || true)
    if [[ -n "${wifi}" ]]; then
        printf 'Connected to %s\n' "${wifi}"
    elif [[ -n "${eth}" ]]; then
        printf 'Ethernet connected\n'
    else
        printf 'Not connected\n'
    fi
}

bluetooth_status() {
    if ! bluetoothctl show 2>/dev/null | grep -q 'Powered: yes'; then
        printf 'Off\n'
        return
    fi
    local names
    names="$(bluetoothctl devices Connected 2>/dev/null | cut -d' ' -f3- | paste -sd ',' | sed 's/,/, /g' || true)"
    printf 'On · %s\n' "${names:-no devices}"
}

sound_status() {
    local vol nick
    vol="$(wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null || true)"
    if [[ -z "${vol}" ]]; then
        printf 'No output device\n'
        return
    fi
    nick="$(wpctl inspect @DEFAULT_AUDIO_SINK@ 2>/dev/null | sed -n 's/.*node\.nick = "\(.*\)"/\1/p' | head -n1 || true)"
    if [[ "${vol}" == *MUTED* ]]; then
        vol="Muted"
    else
        vol="$(awk '{printf "%d%%", $2 * 100 + 0.5}' <<<"${vol}")"
    fi
    printf '%s%s\n' "${vol}" "${nick:+ · ${nick}}"
}

brightness_status() {
    local pct
    pct="$(brightnessctl -m 2>/dev/null | awk -F, 'NR==1 {print $4}' || true)"
    printf '%s\n' "${pct:-Unavailable}"
}

displays_status() {
    local raw
    raw="$(mmsg get all-monitors 2>/dev/null || true)"
    python3 - "${raw}" <<'PY'
import json, sys
try:
    mons = json.loads(sys.argv[1]).get("monitors", [])
    parts = [
        "Laptop" if m.get("name", "").startswith("eDP") else f"{m.get('width')}×{m.get('height')}"
        for m in mons
    ]
    parts.sort(key=lambda s: s != "Laptop")
    print(" + ".join(parts) if parts else "Arrange screens")
except Exception:
    print("Arrange screens")
PY
}

wallpaper_status() {
    if [[ -s "${WALL_STATE}" ]]; then
        local wall
        wall="$(head -n 1 "${WALL_STATE}")"
        wall="$(basename "${wall}")"
        printf '%s\n' "${wall%.*}"
    else
        printf 'Default\n'
    fi
}

font_status() {
    python3 /home/rahul/.config/mango/scripts/apply-font.py --label 2>/dev/null || printf 'Fira Code\n'
}

power_status() {
    case "$(powerprofilesctl get 2>/dev/null || true)" in
        performance) printf 'Performance\n' ;;
        power-saver) printf 'Power saver\n' ;;
        balanced)    printf 'Balanced\n' ;;
        *)           printf 'Unavailable\n' ;;
    esac
}

dnd_status() {
    if makoctl mode 2>/dev/null | grep -qx 'do-not-disturb'; then
        printf 'On\n'
    else
        printf 'Off\n'
    fi
}

clipboard_status() {
    local n
    n="$(cliphist list 2>/dev/null | wc -l || echo 0)"
    if ((n == 0)); then
        printf 'Empty\n'
    elif ((n == 1)); then
        printf '1 item\n'
    else
        printf '%d items\n' "${n}"
    fi
}

bluetooth_menu() {
    local powered toggle_label connected_macs
    if bluetoothctl show 2>/dev/null | grep -q 'Powered: yes'; then
        powered=1
        toggle_label="󰂲  Turn Bluetooth Off"
    else
        powered=0
        toggle_label="󰂯  Turn Bluetooth On"
    fi

    connected_macs="$(bluetoothctl devices Connected 2>/dev/null | awk '{print $2}' || true)"

    local -a labels=("${toggle_label}")
    local -a actions=("toggle")
    local line mac name state_tag

    while IFS= read -r line; do
        [[ -z "${line}" ]] && continue
        mac="$(awk '{print $2}' <<<"${line}")"
        name="$(cut -d' ' -f3- <<<"${line}")"
        if grep -Fxq "${mac}" <<<"${connected_macs}"; then
            state_tag="Connected"
            actions+=("disconnect:${mac}:${name}")
        else
            state_tag="Paired"
            actions+=("connect:${mac}:${name}")
        fi
        labels+=("󰂱  ${name}  ·  ${state_tag}")
    done < <(bluetoothctl devices Paired 2>/dev/null || true)

    local idx
    idx="$(printf '%s\n' "${labels[@]}" | fuzzel_menu '󰂯  ' 'Bluetooth…' "${#labels[@]}" --index --width=46 --line-height=32 || true)"
    [[ -z "${idx}" ]] && return 0

    local act="${actions[$idx]}"
    if [[ "${act}" == "toggle" ]]; then
        if ((powered == 1)); then
            bluetoothctl power off >/dev/null
            notify-send -t 1500 "Bluetooth" "Powered off"
        else
            bluetoothctl power on >/dev/null
            notify-send -t 1500 "Bluetooth" "Powered on"
        fi
        pkill -RTMIN+2 mangobar 2>/dev/null || true
    elif [[ "${act}" == connect:* ]]; then
        local target_mac="${act#connect:}"
        local target_name="${target_mac#*:}"
        target_mac="${target_mac%%:*}"
        if bluetoothctl connect "${target_mac}" >/dev/null 2>&1; then
            notify-send -t 1800 "Bluetooth" "Connected to ${target_name}"
        else
            notify-send -u critical -t 2000 "Bluetooth" "Failed to connect to ${target_name}"
        fi
        pkill -RTMIN+2 mangobar 2>/dev/null || true
    elif [[ "${act}" == disconnect:* ]]; then
        local target_mac="${act#disconnect:}"
        local target_name="${target_mac#*:}"
        target_mac="${target_mac%%:*}"
        bluetoothctl disconnect "${target_mac}" >/dev/null 2>&1 || true
        notify-send -t 1500 "Bluetooth" "Disconnected ${target_name}"
        pkill -RTMIN+2 mangobar 2>/dev/null || true
    fi
}

brightness_menu() {
    local cur choice pct
    cur="$(brightness_status)"
    local -a levels=("10%" "25%" "50%" "75%" "100%")
    local -a labels=()
    for pct in "${levels[@]}"; do
        if [[ "${pct}" == "${cur}" ]]; then
            labels+=("󰃠  ${pct}  ·  current")
        else
            labels+=("󰃠  ${pct}")
        fi
    done

    local idx
    idx="$(printf '%s\n' "${labels[@]}" | fuzzel_menu '󰃠  ' "Brightness (${cur})…" "${#labels[@]}" --index --width=36 --line-height=32 || true)"
    [[ -z "${idx}" ]] && return 0

    choice="${levels[$idx]}"
    brightnessctl -q set "${choice}"
    notify-send -t 1200 "Brightness" "Set to ${choice}"
}

displays_menu() {
    if command -v wdisplays >/dev/null 2>&1; then
        setsid -f wdisplays >/dev/null 2>&1
        return 0
    fi

    local raw info
    raw="$(mmsg get all-monitors 2>/dev/null || true)"
    info="$(python3 - "${raw}" <<'PY'
import json, sys
try:
    mons = json.loads(sys.argv[1]).get("monitors", [])
    if not mons:
        print("Unable to read monitors")
    for m in mons:
        tag = "active" if m.get("active") else "inactive"
        print(f"󰍹  {m.get('name')}  ·  {m.get('width')}×{m.get('height')}  ·  {tag}  ·  {m.get('layout_symbol')}")
except Exception:
    print("Unable to read monitors")
PY
)"

    local count
    count="$(printf '%s\n' "${info}" | wc -l)"
    printf '%s\n' "${info}" | fuzzel_menu '󰍹  ' 'Connected displays' "${count}" --width=54 --line-height=32 >/dev/null || true
}

power_menu() {
    local cur idx profile label
    cur="$(power_status)"
    local -a ids=("performance" "balanced" "power-saver")
    local -a names=("Performance" "Balanced" "Power saver")
    local -a descs=("Fastest; uses more battery" "Default balanced profile" "Longest battery life")
    local -a labels=()

    for i in "${!ids[@]}"; do
        label="󰓅  ${names[$i]}  ·  ${descs[$i]}"
        [[ "${names[$i]}" == "${cur}" ]] && label="${label} (current)"
        labels+=("${label}")
    done

    idx="$(printf '%s\n' "${labels[@]}" | fuzzel_menu '󰓅  ' 'Power mode…' 3 --index --width=54 --line-height=32 || true)"
    [[ -z "${idx}" ]] && return 0

    profile="${ids[$idx]}"
    powerprofilesctl set "${profile}"
    notify-send -t 1500 "Power Mode" "Set to ${names[$idx]}"
}

shortcuts_menu() {
    cat <<'EOF' | fuzzel_menu '󰌌  ' 'Search keyboard shortcuts…' 14 --width=62 --line-height=28 >/dev/null || true
Super + Return         Open terminal (footclient)
Super + Space / D      App launcher (fuzzel)
Super + I              Settings menu
Super + B              Browser (LibreWolf)
Super + E              File manager (Yazi)
Super + V              Clipboard history
Super + W              Wallpaper & theme picker
Super + Shift + W      Color theme picker
Super + Shift + F      System font picker
Super + N / Shift + N  Next / previous tiling layout
Super + F / M          Toggle floating / fullscreen
Super + Q / Alt + F4   Close focused window
Super + H/J/K/L        Focus window (+ Shift to move)
Super + 1..4           Switch workspace (+ Shift to move)
4-finger swipe L / R   Next / previous workspace
Super + Ctrl + L       Lock screen (hyprlock)
Super + Escape         Power menu (wlogout)
Super + Shift + P      Suspend
Super + Shift + S      Region screenshot to clipboard
Print                  Full screen screenshot to clipboard
Super + Shift + R      Reload MangoWM config
EOF
}

if [[ "${MODE}" == "--bluetooth" ]]; then
    bluetooth_menu
    exit 0
elif [[ "${MODE}" == "--brightness" ]]; then
    brightness_menu
    exit 0
fi

ROWS=(
    "󰤨  Wi-Fi & Network         · $(wifi_status)"
    "󰂯  Bluetooth               · $(bluetooth_status)"
    "󰕾  Sound                   · $(sound_status)"
    "󰃠  Brightness              · $(brightness_status)"
    "󰍹  Displays                · $(displays_status)"
    "󰸉  Wallpaper & Theme       · $(wallpaper_status)"
    "󰏘  Color Theme             · Switch palette"
    "󰛖  Font                    · $(font_status)"
    "󰓅  Power Mode              · $(power_status)"
    "󰂛  Do Not Disturb          · $(dnd_status)"
    "󰃢  Clear Clipboard History · $(clipboard_status)"
    "󰌌  Keyboard Shortcuts      · Cheatsheet"
)

if [[ "${MODE}" == "--print" ]]; then
    printf '%s\n' "${ROWS[@]}"
    exit 0
fi

CHOICE="$(printf '%s\n' "${ROWS[@]}" | fuzzel_menu '󰒓  ' 'Search settings…' "${#ROWS[@]}" --index --width=56 --line-height=32 || true)"
[[ -z "${CHOICE}" ]] && exit 0

case "${CHOICE}" in
    0) exec /home/rahul/.config/mango/scripts/wifi-menu.sh ;;
    1) bluetooth_menu ;;
    2) setsid -f pavucontrol >/dev/null 2>&1 ;;
    3) brightness_menu ;;
    4) displays_menu ;;
    5) exec /home/rahul/.config/mango/scripts/theme-wall.sh both ;;
    6) exec /home/rahul/.config/mango/scripts/theme-wall.sh theme ;;
    7) exec /home/rahul/.config/mango/scripts/font-picker.sh ;;
    8) power_menu ;;
    9)
        if [[ "$(dnd_status)" == "On" ]]; then
            makoctl mode -t do-not-disturb >/dev/null
            notify-send -t 1500 "Do Not Disturb" "Notifications enabled"
        else
            notify-send -u low -t 1200 "Do Not Disturb" "Notifications silenced"
            makoctl mode -t do-not-disturb >/dev/null
        fi
        ;;
    10)
        cliphist wipe
        notify-send -t 1500 "Clipboard" "History cleared"
        ;;
    11) shortcuts_menu ;;
esac
