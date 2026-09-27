#!/usr/bin/env bash
# Network state for eww: wifi radio, the primary connection, and whether a
# Proton VPN tunnel is up. Re-emits on every NetworkManager change.

emit() {
  local primary vpn
  primary=$(nmcli -t -f TYPE,STATE,CONNECTION device |
    grep -E '^(ethernet|wifi):connected:' | head -1)
  vpn=$(nmcli -t -f NAME,TYPE connection show --active |
    grep -iE '^proton.*:(wireguard|vpn)$' | head -1)
  jq -nc \
    --arg radio "$(nmcli radio wifi)" \
    --arg type "$(cut -d: -f1 <<<"$primary")" \
    --arg conn "$(cut -d: -f3- <<<"$primary")" \
    --arg vpn "${vpn%:*}" \
    '{ wifi: ($radio == "enabled"), type: $type, conn: $conn, vpn: ($vpn != ""), vpnName: $vpn }'
}

emit
nmcli monitor | while read -r _; do
  while read -r -t 0.3 _; do :; done
  emit
done
