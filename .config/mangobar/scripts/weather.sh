#!/usr/bin/env bash
set -euo pipefail

CACHE_DIR="${XDG_CACHE_HOME:-/home/rahul/.cache}"
LOC_CACHE="${CACHE_DIR}/mangobar-location.json"
WEATHER_CACHE="${CACHE_DIR}/mangobar-weather.json"
MANUAL_LOC="/home/rahul/.config/mangobar/weather-location"

LOC_TTL=21600
WEATHER_TTL=1500

is_fresh() {
    local file="$1" ttl="$2"
    [[ -s "${file}" ]] || return 1
    local mtime now
    mtime="$(stat -c %Y "${file}" 2>/dev/null || echo 0)"
    now="$(date +%s)"
    ((now - mtime < ttl))
}

map_wmo() {
    local code="$1" is_day="$2"
    case "${code}" in
        0)
            if [[ "${is_day}" == "1" ]]; then printf '󰖙|Clear sky\n'; else printf '󰖔|Clear sky\n'; fi ;;
        1)
            if [[ "${is_day}" == "1" ]]; then printf '󰖙|Mainly clear\n'; else printf '󰖔|Mainly clear\n'; fi ;;
        2)
            if [[ "${is_day}" == "1" ]]; then printf '󰖕|Partly cloudy\n'; else printf '󰼱|Partly cloudy\n'; fi ;;
        3)              printf '󰖐|Overcast\n' ;;
        45|48)          printf '󰖑|Fog\n' ;;
        51|53|55|56|57) printf '󰖗|Drizzle\n' ;;
        61|63|66|80|81) printf '󰖗|Rain\n' ;;
        65|67|82)       printf '󰖖|Heavy rain\n' ;;
        71|73|75|77|85|86) printf '󰖘|Snow\n' ;;
        95|96|99)       printf '󰖓|Thunderstorm\n' ;;
        *)              printf '󰖐|Cloudy\n' ;;
    esac
}

fetch_location() {
    mkdir -p "${CACHE_DIR}"

    if [[ -s "${MANUAL_LOC}" ]]; then
        local lat lon city
        IFS=',' read -r lat lon city < "${MANUAL_LOC}"
        lat="${lat//[[:space:]]/}"
        lon="${lon//[[:space:]]/}"
        city="${city#"${city%%[![:space:]]*}"}"
        city="${city%"${city##*[![:space:]]}"}"
        if [[ -n "${lat}" && -n "${lon}" ]]; then
            jq -cn --arg lat "${lat}" --arg lon "${lon}" --arg city "${city:-Local}" \
                '{lat:$lat,lon:$lon,city:$city}' > "${LOC_CACHE}.tmp" &&
                mv -f "${LOC_CACHE}.tmp" "${LOC_CACHE}"
            return 0
        fi
    fi

    local raw
    if raw="$(curl -sf --max-time 5 "https://ipwho.is/")" &&
       jq -e '.success == true and .latitude != null and .longitude != null' >/dev/null 2>&1 <<<"${raw}"; then
        jq -c '{lat: (.latitude | tostring), lon: (.longitude | tostring), city: (.city // "Local")}' <<<"${raw}" > "${LOC_CACHE}.tmp" &&
            mv -f "${LOC_CACHE}.tmp" "${LOC_CACHE}"
        return 0
    fi

    if raw="$(curl -sf --max-time 5 "https://ipinfo.io/json")" &&
       jq -e '(.loc // "") | test("^[-0-9.]+,[-0-9.]+$")' >/dev/null 2>&1 <<<"${raw}"; then
        jq -c '{lat: (.loc | split(",")[0]), lon: (.loc | split(",")[1]), city: (.city // "Local")}' <<<"${raw}" > "${LOC_CACHE}.tmp" &&
            mv -f "${LOC_CACHE}.tmp" "${LOC_CACHE}"
        return 0
    fi

    return 1
}

fetch_weather() {
    mkdir -p "${CACHE_DIR}"

    if [[ -s "${MANUAL_LOC}" ]] || ! is_fresh "${LOC_CACHE}" "${LOC_TTL}"; then
        fetch_location || [[ -s "${LOC_CACHE}" ]] || return 1
    fi

    local lat lon city
    IFS=$'\t' read -r lat lon city < <(
        jq -r '[.lat, .lon, (.city // "Local")] | @tsv' "${LOC_CACHE}" 2>/dev/null
    ) || return 1
    [[ -n "${lat}" && -n "${lon}" ]] || return 1

    local url raw
    url="https://api.open-meteo.com/v1/forecast?latitude=${lat}&longitude=${lon}&current=temperature_2m,apparent_temperature,relative_humidity_2m,weather_code,wind_speed_10m,is_day&timezone=auto"
    raw="$(curl -sf --max-time 6 "${url}")" || return 1

    local temp feels humidity code wind is_day
    IFS=$'\t' read -r temp feels humidity code wind is_day < <(
        jq -r '.current | [(.temperature_2m | round), (.apparent_temperature | round), (.relative_humidity_2m | round), .weather_code, (.wind_speed_10m | round), (.is_day // 1)] | @tsv' <<<"${raw}" 2>/dev/null
    ) || return 1

    local mapped icon desc
    mapped="$(map_wmo "${code}" "${is_day}")"
    icon="${mapped%%|*}"
    desc="${mapped#*|}"

    jq -cn \
        --arg icon "${icon}" \
        --arg desc "${desc}" \
        --arg temp "${temp}" \
        --arg feels "${feels}" \
        --arg humidity "${humidity}" \
        --arg wind "${wind}" \
        --arg city "${city}" \
        '{icon:$icon,desc:$desc,temp:$temp,feels:$feels,humidity:$humidity,wind:$wind,city:$city}' > "${WEATHER_CACHE}.tmp" &&
        mv -f "${WEATHER_CACHE}.tmp" "${WEATHER_CACHE}"
}

show_notify() {
    local icon desc temp feels humidity wind city
    IFS=$'\t' read -r icon desc temp feels humidity wind city < <(
        jq -r '[.icon, .desc, .temp, .feels, .humidity, .wind, .city] | @tsv' "${WEATHER_CACHE}" 2>/dev/null
    ) || return 1
    notify-send -t 4000 "Weather · ${city}" "${icon}  ${desc} · ${temp}°C (feels ${feels}°C)"$'\n'"Humidity ${humidity}% · Wind ${wind} km/h"
}

case "${1:-}" in
    --notify)
        [[ -s "${WEATHER_CACHE}" ]] || fetch_weather || true
        if [[ -s "${WEATHER_CACHE}" ]]; then
            show_notify || notify-send -t 2500 "Weather" "Unable to read weather cache"
        else
            notify-send -t 2500 "Weather" "Unable to fetch weather"
        fi
        ;;
    --refresh)
        if fetch_weather; then
            pkill -RTMIN+3 mangobar 2>/dev/null || true
            show_notify || true
        else
            notify-send -t 2500 "Weather" "Unable to fetch weather"
        fi
        ;;
    *)
        is_fresh "${WEATHER_CACHE}" "${WEATHER_TTL}" || fetch_weather || true
        icon=""
        if [[ -s "${WEATHER_CACHE}" ]]; then
            icon="$(jq -r '.icon // empty' "${WEATHER_CACHE}" 2>/dev/null || true)"
        fi
        printf '%s\n' "${icon:-󰖐}"
        ;;
esac
