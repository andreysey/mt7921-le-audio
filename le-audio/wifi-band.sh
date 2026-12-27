#!/usr/bin/env bash
# For tests: wifi-band.sh 2 = 2.4 GHz until undone or restart, wifi-band.sh 5 = back to the saved 5 GHz setting
U=$(nmcli -g GENERAL.CON-UUID dev show wlp2s0); f=~/le-audio/.wifi-saved-bssid
[ -n "$U" ] || U=$(cat ~/le-audio/.wifi-uuid); echo "$U" > ~/le-audio/.wifi-uuid
b=$(nmcli -g 802-11-wireless.bssid con show "$U" | tr -d '\\'); [ -n "$b" ] && echo "$b" > "$f"
if [ "$1" = 2 ]; then nmcli con modify --temporary "$U" 802-11-wireless.bssid "" 802-11-wireless.band bg
else nmcli con modify --temporary "$U" 802-11-wireless.band a 802-11-wireless.bssid "$(cat "$f")"; fi
nmcli -w 25 con up "$U" >/dev/null 2>&1
for i in 1 2 3 4 5 6 7 8; do ping -c1 -W1 1.1.1.1 >/dev/null 2>&1 && break; sleep 1; done; iw dev wlp2s0 link | grep freq
