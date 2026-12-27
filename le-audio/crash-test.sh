#!/usr/bin/env bash
# Opens and closes the LE Audio link again and again to see how often the Bluetooth chip crashes.
# Usage: crash-test.sh   (10 rounds on 2.4 GHz with a download running, 10 on 5 GHz, about 6 minutes, Ctrl+C is safe)
D=$(dirname "$(readlink -f "$0")"); . "$D/common.sh"; N=${N:-10}; BANDS=${BANDS:-"2 5"}
out=$D/crash-$(date +%Y%m%d-%H%M%S); mkdir -m 700 "$out"; log=$out/result.txt; say(){ echo "$*" | tee -a "$log"; }
crashes(){ journalctl -k -b --no-pager 2>/dev/null | grep -c 'Mediatek coredump end'; }
cigfail(){ journalctl -k -b --no-pager 2>/dev/null | grep -c 'Opcode 0x2065 failed'; }
links(){ ls -d /sys/class/bluetooth/hci*:* 2>/dev/null | wc -l; }
waitlinks(){ for _ in $(seq 1 "$2"); do n=$(links); { [ "$1" = open ] && [ "$n" -ge 3 ]; } || { [ "$1" = closed ] && [ "$n" -le 1 ]; } && return 0; sleep 1; done; return 1; }
connect(){ for _ in 1 2 3; do timeout 60 "$D/headphones.sh" le 2>&1 | grep -q "is in use" && return 0; sleep 5; done; return 1; }
stuck=0
need(){ connect1 && return 0
  say "$(date +%T) no connection, restarting the laptop's Bluetooth"; bluetoothctl --timeout 8 power off >/dev/null 2>&1; sleep 3; bluetoothctl --timeout 8 power on >/dev/null 2>&1; sleep 4
  connect1 && { stuck=$((stuck+1)); say "STUCK: the chip accepted connections again only after a Bluetooth restart"; return 0; }
  echo "Turn the headphones OFF, wait 5 seconds, turn them ON, then press Enter."; read -r -t 120; sleep 4; connect && { say "connected after turning the headphones off and on"; return 0; }
  say "Stopped: the headphones do not connect."; exit 1; }
# one attempt without the automatic Bluetooth restart, so that a stuck chip is noticed
connect1(){ NORESTART=1 timeout 60 "$D/headphones.sh" le 2>&1 | grep -q "is in use" || { sleep 4; NORESTART=1 timeout 60 "$D/headphones.sh" le 2>&1 | grep -q "is in use"; }; }
w=$XDG_RUNTIME_DIR/crash-$$.wav; bg=; T0=$(date +%s)
finish(){ trap - EXIT; trap "" INT TERM HUP; [ -n "$bg" ] && kill $bg 2>/dev/null; echo; echo "Putting everything back..."; touch "$out/stop"
  [ -n "${NOREC:-}" ] || for _ in 1 2 3 4 5 6; do [ -e "$out/finished" ] && break; sleep 1; done
  "$D/wifi-band.sh" 5; connect && echo "Headphones: LE Audio" || echo "Headphones did not come back. Turn them off and on, then run ~/le-audio/headphones.sh le"
  journalctl -k --since "@$T0" -b --no-pager -o short-precise 2>/dev/null | grep -E 'Bluetooth|usb 3-2' > "$out/kernel.txt"
  rm -f "$w" "$out"/{stop,finished,recording}; ls -lh "$out" | awk 'NR>1{print "  "$5,$9}'; echo "Saved in $out. Tell Claude: done"; exit; }
echo "Stop music and calls first. Headphones on and nearby. Bluetooth and Wi-Fi may drop briefly."
if [ -z "${NOREC:-}" ]; then echo "Your password is needed only for the Bluetooth recording."; sudo -v || exit 1; sudo bash "$D/crash-record.sh" "$out" "$(id -u):$(id -g)" &
  for _ in 1 2 3 4 5; do [ -e "$out/recording" ] || [ -e "$out/record-failed" ] && break; sleep 1; done; [ -e "$out/recording" ] || { echo "The recording did not start."; touch "$out/stop"; exit 1; }; echo "Recording."; fi
trap finish EXIT; trap 'exit 1' INT TERM HUP
python3 -c "
import wave,sys;w=wave.open(sys.argv[1],'wb');w.setnchannels(2);w.setsampwidth(2);w.setframerate(48000);w.writeframes(bytes(48000*4*8));w.close()" "$w"
total=0
for b in $BANDS; do
  say "== Wi-Fi $([ "$b" = 2 ] && echo 2.4 || echo 5) GHz: $("$D/wifi-band.sh" "$b" | xargs)"; need
  valid=0; c0=$(crashes); f0=$(cigfail)
  for i in $(seq 1 "$N"); do
    card=bluez_card.$(address | tr : _); c=$(crashes); f=$(cigfail)
    s=$(pactl list short sinks | awk '/bluez/{print $2}' | head -1)
    [ -n "$s" ] && { timeout 12 pw-play --target "$s" "$w" 2>/dev/null & }
    curl -s -m 9 -o /dev/null https://fsn1-speed.hetzner.com/100MB.bin & bg=$!
    waitlinks open 8 && o=opened || o="not opened"; sleep 3
    pactl set-card-profile "$card" off 2>/dev/null; waitlinks closed 6 && k=closed || k="not closed"; sleep 3
    [ "$o$k" = openedclosed ] && valid=$((valid+1)); r=ok; [ "$(cigfail)" -gt "$f" ] && r="command refused"
    if [ "$(crashes)" -gt "$c" ]; then r="CRASH"; total=$((total+1)); fi
    say "round $i $(date +%T): $o, $k, $r"
    if [ $total -ge 4 ]; then say "4 crashes, that is enough."; break 2; fi
    if [ "$r" = CRASH ]; then sleep 15; need; else pactl set-card-profile "$card" bap-sink 2>/dev/null || need; fi
  done
  say "Summary: $valid valid rounds, $(($(cigfail)-f0)) refused commands, $(($(crashes)-c0)) crashes, chip stuck so far: $stuck"
done
