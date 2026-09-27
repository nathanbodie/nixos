#!/usr/bin/env bash
# External monitor brightness over DDC/CI (desktop monitors have no backlight).
#   brightness.sh get              JSON list of { bus, name, value }
#   brightness.sh set <bus> <pct>  debounced setvcp
cache=${XDG_RUNTIME_DIR:-/tmp}/eww-ddc

buses() {
  # "<bus> <connector>" per display, cached since detect takes seconds.
  [ -s "$cache.buses" ] || ddcutil detect --terse 2>/dev/null | awk '
    /I2C bus:/       { bus = $3; sub(".*i2c-", "", bus) }
    /DRM connector:/ { name = $3; sub("^card[0-9]+-", "", name); print bus, name }
  ' > "$cache.buses"
  cat "$cache.buses"
}

case $1 in
  get)
    buses | while read -r bus name; do
      value=$(ddcutil --bus "$bus" getvcp 10 --terse 2>/dev/null | awk '{ print $4 }')
      jq -nc --arg bus "$bus" --arg name "$name" --arg v "${value:-0}" \
        '{ bus: $bus, name: $name, value: ($v | tonumber) }'
    done | jq -sc .
    ;;
  set)
    bus=$2
    echo "${3%.*}" > "$cache.$bus"
    # A single writer per bus drains the latest target; DDC writes are slow,
    # so intermediate slider values are skipped instead of queued.
    exec 9> "$cache.$bus.lock"
    flock -n 9 || exit 0
    last=
    while :; do
      sleep 0.15
      v=$(cat "$cache.$bus")
      [ "$v" = "$last" ] && break
      ddcutil --bus "$bus" --noverify setvcp 10 "$v"
      last=$v
    done
    ;;
esac
