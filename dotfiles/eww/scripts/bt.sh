#!/usr/bin/env bash
# Bluetooth power state and connected device names for eww.
on=false
bluetoothctl show | grep -q 'Powered: yes' && on=true
devs=$(bluetoothctl devices Connected | cut -d' ' -f3- | paste -sd, | sed 's/,/, /g')
jq -nc --argjson on "$on" --arg devs "$devs" '{ on: $on, devs: $devs }'
