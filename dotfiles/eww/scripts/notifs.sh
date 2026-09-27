#!/usr/bin/env bash
# mako history (newest first) and do-not-disturb state for eww.
#   notifs.sh          print JSON
#   notifs.sh clear    dismiss everything and hide it from the history
#   notifs.sh dnd      toggle do-not-disturb
# Actions push the new state to eww straight away instead of waiting for the
# next poll.
#
# mako has no way to clear its history, so "clear" records the newest id seen
# and older entries are filtered out. Ids restart with mako, so the marker is
# keyed on mako's pid.
marker=${XDG_RUNTIME_DIR:-/tmp}/eww-notifs-cleared
pid=$(pgrep -f '/bin/mako$' | head -1)

case $1 in
  clear)
    max=$( { makoctl list -j; makoctl history -j; } | jq -s '[.[][].id] | max // 0')
    echo "$pid $max" > "$marker"
    makoctl dismiss --all
    ;;
  dnd)
    makoctl mode -t do-not-disturb > /dev/null
    ;;
esac
if [ -n "$1" ]; then
  eww update notifs="$("$0")"
  exit
fi

after=0
if [ -f "$marker" ]; then
  read -r mpid mid < "$marker"
  [ "$mpid" = "$pid" ] && after=$mid
fi

dnd=false
makoctl mode | grep -qx do-not-disturb && dnd=true
makoctl history -j | jq -c --argjson dnd "$dnd" --argjson after "$after" '{
  dnd: $dnd,
  items: [ map(select(.id > $after))[:20][]
           | { app: .app_name, summary, body: (.body | gsub("<[^>]*>"; "")) } ]
}'
