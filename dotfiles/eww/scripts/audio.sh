#!/usr/bin/env bash
# Default sink/source state and device lists for eww, plus the actions its
# widgets call.
#   audio.sh listen                    stream JSON on every pulse change
#   audio.sh vol  sink|source <pct>    set volume
#   audio.sh mute sink|source          toggle mute
#   audio.sh default sink|source <name>

emit() {
  jq -nc \
    --arg sink "$(pactl get-default-sink)" \
    --arg src "$(pactl get-default-source)" \
    --argjson sinks "$(pactl -f json list sinks)" \
    --argjson sources "$(pactl -f json list sources)" '
    def vol: .volume | to_entries[0].value.value_percent | rtrimstr("%") | tonumber;
    def dev($d): { name, desc: .description, active: (.name == $d) };
    ($sinks   | map(select(.name == $sink))[0]) as $s |
    ($sources | map(select(.name == $src))[0])  as $m |
    {
      vol:      (($s | vol?) // 0),
      muted:    ($s.mute // false),
      mic:      (($m | vol?) // 0),
      micMuted: ($m.mute // false),
      sinks:    ($sinks | map(dev($sink))),
      sources:  ($sources | map(select(.name | endswith(".monitor") | not) | dev($src)))
    }'
}

case $1 in
  listen)
    emit
    pactl subscribe | grep --line-buffered -E "'change' on (sink|source|server)" |
      while read -r _; do
        # Coalesce bursts (e.g. a slider drag) into one update.
        while read -r -t 0.05 _; do :; done
        emit
      done
    ;;
  vol)     pactl "set-$2-volume" "@DEFAULT_${2^^}@" "${3%.*}%" ;;
  mute)    pactl "set-$2-mute" "@DEFAULT_${2^^}@" toggle ;;
  default) pactl "set-default-$2" "$3" ;;
esac
