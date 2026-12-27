#!/usr/bin/env bash
# Lets the home Wi-Fi use 2.4 and 5 GHz again and any access point of that name.
U=$(nmcli -g GENERAL.CON-UUID dev show wlp2s0)   # the Wi-Fi profile in use
nmcli con modify "$U" 802-11-wireless.band "" 802-11-wireless.bssid "" && nmcli -w 30 con up "$U"
