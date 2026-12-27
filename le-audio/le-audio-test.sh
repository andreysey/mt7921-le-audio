#!/usr/bin/env bash
# LE Audio test, music only, 10 minutes. Stops by itself if the chip crashes.
set -u; D="$(dirname "$(readlink -f "$0")")"; . "$D/common.sh"
[ -e "$BACKUP" ] || { echo "LE Audio is off. Run ~/le-audio/le-audio-on.sh first."; exit 1; }
echo "Bluetooth and sound restart for a moment. Wi-Fi moves to 5 GHz if your router offers it. Stop music and calls first."
read -rp "Continue? [y/N] " a; [ "$a" = y ] || exit 0
# Wi-Fi: same network, 5 GHz, only until the next reconnect
dev=$(nmcli -t -f DEVICE,TYPE,STATE dev | awk -F: '$2=="wifi"&&$3=="connected"{print $1;exit}')
if [ -n "$dev" ]; then
  con=$(nmcli -g GENERAL.CONNECTION dev show "$dev"); ssid=$(iw dev "$dev" link | sed -n 's/^\s*SSID: //p')
  ap=$(nmcli -t --escape no -f BSSID,FREQ,SSID dev wifi list ifname "$dev" --rescan no | awk -v s="$ssid" '{b=substr($0,1,17); r=substr($0,19); f=r+0; sub(/^[0-9]+ MHz:/,"",r); if (f>5000 && r==s) {print b; exit}}')
  if [ -n "$ap" ]; then nmcli -w 25 con up "$con" ifname "$dev" ap "$ap" >/dev/null && echo "Wi-Fi: 5 GHz" || { echo "Wi-Fi: 5 GHz failed, reconnecting normally"; nmcli -w 25 con up "$con" >/dev/null; }
  else echo "Wi-Fi: no 5 GHz found, unchanged"; fi
fi
C=~/.config/wireplumber/wireplumber.conf.d; mkdir -p "$C"; cp "$D/51-jbl-le-audio.conf" "$C/"
restart_bt || { echo "Bluetooth did not restart. Shut the laptop down fully and try again."; exit 1; }
systemctl --user restart wireplumber; sleep 4
wpctl settings bluetooth.autoswitch-to-headset-profile false >/dev/null   # until the next login
bluetoothctl show | grep Powered; k=$(journalctl -k -b --no-pager | grep -E 'Bluetooth: hci[0-9]: (BT HW|HW/SW|Device setup)')
echo "Chip firmware: $(echo "$k" | grep -o 'Build Time: [0-9]*' | tail -1) (first full load this start: $(echo "$k" | grep -o 'Build Time: [0-9]*' | head -1))"
"$D/headphones.sh" le | tee /dev/stderr | grep -q 'LE Audio is in use' || { echo "Not connected over LE Audio, test stopped."; exit 1; }
echo; echo ">>> Set the volume LOW, then start music. Do not change the sound profile. Ctrl+C ends the test."
t0=$(date '+%F %T'); s0=$SECONDS; min=${1:-10}
while [ $((SECONDS - s0)) -lt $((min * 60)) ]; do
  sleep 10
  bad=$(journalctl -k --since "$t0" --no-pager | grep -E 'hci[0-9].*(coredump|tx timeout|unknown connection handle)|Resetting again' | head -3)
  err=$(journalctl --user --since "$t0" --no-pager | grep -c 'out of playback buffers')
  n=0; for t in $(busctl tree org.bluez --list | grep -E 'pac_.*fd'); do busctl get-property org.bluez "$t" org.bluez.MediaTransport1 State 2>/dev/null | grep -q active && n=$((n + 1)); done
  printf '%s  %3ds  active channels: %s  sound errors: %s\n' "$(date +%T)" $((SECONDS - s0)) "$n" "$err"
  [ -z "$bad" ] || { echo "RESULT: the chip CRASHED after $((SECONDS - s0)) s"; echo "$bad"; exit 1; }
done
echo "RESULT: no crash in $min minutes, sound errors: $err"
