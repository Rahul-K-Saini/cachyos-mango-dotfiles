#!/usr/bin/env bash
set -euo pipefail

ACTION="${1:-}"

send_osd() {
    local text="$1"
    local val="${2:-0}"
    notify-send \
        -a osd \
        -u low \
        -t 1400 \
        -h "string:x-canonical-private-synchronous:osd" \
        -h "int:value:${val}" \
        "${text}"
}

show_volume() {
    local raw pct icon
    raw="$(wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null || true)"
    [[ -z "${raw}" ]] && return 0

    if [[ "${raw}" == *MUTED* ]]; then
        send_osd "󰝟   Muted" 0
        return 0
    fi

    pct="$(awk '{printf "%d", $2 * 100 + 0.5}' <<<"${raw}")"
    if (( pct == 0 )); then
        icon="󰝟"
    elif (( pct < 35 )); then
        icon="󰕿"
    elif (( pct < 70 )); then
        icon="󰖀"
    else
        icon="󰕾"
    fi
    send_osd "${icon}   ${pct}%" "${pct}"
}

show_brightness() {
    local pct icon
    pct="$(brightnessctl -m 2>/dev/null | awk -F, 'NR==1 {gsub(/%/, "", $4); print $4}' || true)"
    [[ -z "${pct}" ]] && return 0

    if (( pct < 35 )); then
        icon="󰃞"
    elif (( pct < 70 )); then
        icon="󰃟"
    else
        icon="󰃠"
    fi
    send_osd "${icon}   ${pct}%" "${pct}"
}

show_mic() {
    local raw
    raw="$(wpctl get-volume @DEFAULT_AUDIO_SOURCE@ 2>/dev/null || true)"
    if [[ "${raw}" == *MUTED* ]]; then
        send_osd "󰍭   Mic Off" 0
    else
        send_osd "󰍬   Mic On" 100
    fi
}

case "${ACTION}" in
    vol-up)
        wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+
        show_volume
        ;;
    vol-down)
        wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-
        show_volume
        ;;
    vol-mute)
        wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle
        show_volume
        ;;
    mic-mute)
        wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle
        pkill -RTMIN+1 mangobar 2>/dev/null || true
        show_mic
        ;;
    bright-up)
        brightnessctl -q set +5%
        show_brightness
        ;;
    bright-down)
        brightnessctl -q set 5%-
        show_brightness
        ;;
    *)
        printf 'Usage: %s {vol-up|vol-down|vol-mute|mic-mute|bright-up|bright-down}\n' "$0" >&2
        exit 1
        ;;
esac
