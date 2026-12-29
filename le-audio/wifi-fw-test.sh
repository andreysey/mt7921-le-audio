#!/usr/bin/env bash
# Same Wi-Fi test for the old and the new Wi-Fi firmware: LE Audio and AAC on 2.4 GHz, LE Audio on 5 GHz as a control.
# Plays only silence. Takes about 3 minutes (radio tests cannot run at the same time). Always goes back to 5 GHz and LE Audio. Result: wifi-fw-<build>-<time>.txt
set -u; D="$(dirname "$(readlink -f "$0")")"; . "$D/common.sh"
k() { journalctl -k -b --no-pager -o short; }
fw=$(k | grep 'mt7921e.*HW/SW Version' | tail -1 | grep -oE 'Build Time: [0-9a-z]+' | awk '{print $3}')
wm=$(k | grep 'mt7921e.*WM Firmware Version' | tail -1 | grep -oE 'Build Time: [0-9a-z]+' | awk '{print $3}')
bt=$(k | grep 'Bluetooth: hci' | grep -oE 'Build Time: [0-9]+' | tail -1 | awk '{print $3}')
out="$D/wifi-fw-$fw-$(date +%H%M%S).txt"; exec > >(tee "$out") 2>&1
start=$(date '+%F %T'); band=5
back() { trap - EXIT INT TERM; "$D/wifi-band.sh" 5 >/dev/null; "$D/headphones.sh" le >/dev/null 2>&1; echo "Back to: $(iw dev wlp2s0 link | awk '/freq/{print $2}') MHz, $("$D/le-audio-check.sh" | grep RESULT)"
  echo "Chip errors during the test:"; journalctl -k --since "$start" --no-pager -o short | grep -iE 'mt7921|mt76|coredump|hci[0-9]: .*(failed|timeout|tx time)|usb .*reset' | grep -v 'Loading' | tail -20; echo "END $(date '+%F %T')"; }
state() { "$D/le-audio-check.sh" | grep RESULT; pactl list cards | grep -A60 'Name: bluez_card' | grep 'Active Profile'; iw dev wlp2s0 link | grep -E 'freq|signal|tx bitrate|rx bitrate' | sed 's/^\s*/    /'; }
echo "START $start"; echo "Wi-Fi firmware: $fw, WM $wm; Bluetooth firmware: $bt; kernel $(uname -r)"
le() { "$D/le-audio-check.sh" | grep -q 'LE Audio is in use'; }
if ! le; then
  echo "Connecting the headphones over LE Audio (up to 1 minute). If nothing happens, turn them off and on."
  NORESTART=1 AGAIN=1 timeout 60 "$D/headphones.sh" le 2>&1 | grep -vE '^ |Settings|profiles'
  le || { echo "STOPPED: no LE Audio connection, nothing measured."; exit 1; }
fi
trap back EXIT; trap 'exit 1' INT TERM
echo "== LE Audio, 5 GHz (control)"; state; "$D/wifi-updown.sh" "LE 5 GHz"
echo "== LE Audio, 2.4 GHz"; "$D/wifi-band.sh" 2; state; for n in 1 2; do "$D/wifi-updown.sh" "LE 2.4 GHz #$n"; done
"$D/wifi-band.sh" 5 >/dev/null   # close the LE Audio links on 5 GHz, not on 2.4
echo "== AAC, 2.4 GHz (control)"; "$D/headphones.sh" classic >/dev/null 2>&1; "$D/wifi-band.sh" 2; state; for n in 1; do "$D/wifi-updown.sh" "AAC 2.4 GHz #$n"; done
