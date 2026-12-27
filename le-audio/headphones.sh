#!/usr/bin/env bash
# Switches only the headphones: headphones.sh le | classic
set -u; D="$(dirname "$(readlink -f "$0")")"; . "$D/common.sh"
case ${1:-} in le) b=le ;; classic) b=bredr ;; *) echo "Use: headphones.sh le   or   headphones.sh classic"; exit 1 ;; esac
a=$(address); [ -n "$a" ] || { echo "$NAME is not paired. Pair it in KDE first."; exit 1; }
if [ $b = le ] && ! bluetoothctl show | grep -q 00001850; then echo "LE Audio is off. Run ~/le-audio/le-audio-on.sh first."; exit 1; fi
echo "Reconnecting the headphones..."
prefer $b || { echo "Could not switch. Turn the headphones off and on and try again; if it still fails, remove them in KDE and pair them again."; exit 1; }
bluetoothctl --timeout 2 scan off >/dev/null 2>&1
[ $b = le ] && i=org.bluez.Bearer.LE1 || i=org.bluez.Bearer.BREDR1
m=$(busctl --timeout=30 call org.bluez "$(device_path "$a")" $i Connect 2>&1) || case $m in
  *"Already Connected"*) ;; # they reconnected by themselves
  *) # the laptop's chip can get stuck and refuse new connections; restarting Bluetooth helps
    ok=; if [ -z "${NORESTART:-}" ] && [ -z "$(bluetoothctl devices Connected)" ]; then echo "No connection. Restarting the laptop's Bluetooth..."
      bluetoothctl --timeout 8 power off >/dev/null 2>&1; sleep 3; bluetoothctl --timeout 8 power on >/dev/null 2>&1; sleep 4
      m=$(busctl --timeout=30 call org.bluez "$(device_path "$a")" $i Connect 2>&1) && ok=1; case $m in *"Already Connected"*) ok=1 ;; esac; fi
    [ -n "$ok" ] || echo "They did not connect ($m). Turn the headphones off and on, then run this again." ;;
esac
sleep 5
if [ $b = le ]; then # the headphones may add a classic connection, and the laptop would then prefer AAC
  busctl --timeout=15 call org.bluez "$(device_path "$a")" org.bluez.Bearer.BREDR1 Disconnect 2>/dev/null; sleep 3
  pactl set-card-profile "bluez_card.${a//:/_}" bap-sink 2>/dev/null || { # after a chip crash the sound service no longer offers LE Audio until it restarts
    if [ -z "${AGAIN:-}" ]; then echo "LE Audio is not offered. Restarting the sound service..."; systemctl --user restart wireplumber; sleep 6; AGAIN=1 exec "$0" le; fi
    echo "Could not choose the LE Audio music profile. Turn Bluetooth off and on in KDE, then run this again."; }
  sleep 3
fi
"$D/le-audio-check.sh"
