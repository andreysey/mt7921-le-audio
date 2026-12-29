#!/usr/bin/env bash
# Records about 1 minute of Bluetooth control traffic while connecting the headphones over LE Audio:
# try 1 as things are, try 2 after restarting the Bluetooth service. The recording stays private (may contain keys).
set -u; D="$(dirname "$(readlink -f "$0")")"; . "$D/common.sh"
summary() { # connection-related commands and events only, no keys
  awk '/^[<>@=]/ { show = ($0 ~ /Create Connection|Connection Complete|Disconnect|Accept List|Extended Scan Enable|Command Disallowed/); n=0 }
       show && n++ < 9 && !/[Kk]ey|Random number|diversifier/ { print }' "$1" | cut -c1-110; }
if [ "${1:-}" = --summary ]; then summary "$2"; exit; fi
a=$(address); [ -n "$a" ] || { echo "Headphones not paired."; exit 1; }
sudo -v || exit 1
o="$D/le-connect-$(date +%Y%m%d-%H%M%S)"; mkdir -m 700 "$o"; log="$o/btmon.txt"; (umask 077; : > "$log")
sudo timeout -s INT 58 btmon -t >> "$log" 2>&1 & m=$!; sleep 1
try() { echo "$(date +%T) $1: $(busctl --timeout=20 call org.bluez "$(device_path "$a")" org.bluez.Bearer.LE1 Connect 2>&1 || true)" | tee -a "$o/result.txt"; sleep 1
  bluetoothctl info "$a" | grep -E 'LE.Connected' | tee -a "$o/result.txt"; }
try "Try 1 (as is)"
if ! bluetoothctl info "$a" | grep -q 'LE.Connected: yes'; then sudo systemctl restart bluetooth; sleep 4; bluetoothctl --timeout 4 power on >/dev/null 2>&1; try "Try 2 (Bluetooth service restarted)"; fi
echo "Finishing the recording..."; wait $m; summary "$log" > "$o/summary.txt"
echo "DONE: $(wc -l < "$log") lines recorded, $o"
