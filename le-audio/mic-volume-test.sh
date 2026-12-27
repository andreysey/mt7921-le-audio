#!/usr/bin/env bash
# Is the headphones' microphone quiet, or was its volume low? Records 2 x 12 s: at the current volume and at 100 %. Recordings stay on this laptop.
set -u; D="$(dirname "$(readlink -f "$0")")"; . "$D/common.sh"
a=$(address); [ -n "$a" ] || { echo "$NAME is not paired."; exit 1; }; card=bluez_card.${a//:/_}; O=$D/recordings; mkdir -p "$O"; chmod 700 "$O"; L=$O/mic-volume.txt
"$D/le-audio-check.sh" | grep -q 'LE Audio is in use' || { echo "LE Audio is not in use. Run ~/le-audio/headphones.sh le first."; exit 1; }
vol() { LC_ALL=C pactl get-source-volume "$src" | grep -oE '[0-9]+%' | head -1; }
src=; old=
back() { trap - EXIT; [ -n "$src" ] && [ -n "$old" ] && pactl set-source-volume "$src" "$old" 2>/dev/null; echo "Switching back to music..."; pactl set-card-profile "$card" bap-sink 2>/dev/null; sleep 5; "$D/le-audio-check.sh" | tail -1; echo "Tell Claude: done"; }
echo "Pause your music. Speak at the same normal loudness in both parts."; read -rp "Press Enter to start (switching takes about 10 seconds)... "
trap back EXIT; trap 'exit 1' INT TERM HUP
heard() { # is there any sound at all in file $1?
  python3 -I - "$1" <<'P'
import sys, wave, array
try: w = wave.open(sys.argv[1])
except Exception: sys.exit(1)
a = array.array("h"); a.frombytes(w.readframes(w.getnframes()))
sys.exit(0 if sum(abs(x) > 1 for x in a) > 200 else 1)
P
}
ok=; for try in 1 2 3; do
  echo "Turning the microphone on (try $try of 3)..."; pactl set-card-profile "$card" bap-duplex || exit 1
  src=; for _ in $(seq 15); do src=$(pactl list short sources | awk '/bluez_input/{print $2; exit}'); [ -n "$src" ] && break; sleep 1; done
  [ -n "$src" ] && { echo ">>> Keep saying \"hello, hello\" until it says READY"; for _ in 1 2 3 4 5; do sleep 1; timeout -s INT 3 pw-record --target "$src" --rate 32000 --channels 1 --format s16 "$O/probe.wav"; heard "$O/probe.wav" && { ok=1; break; }; done; }
  rm -f "$O/probe.wav"; [ -n "$ok" ] && break
  echo "  no sound from the microphone, switching again"; pactl set-card-profile "$card" bap-sink; sleep 8; done
[ -n "$ok" ] || { echo "RESULT: the microphone link did not work in 3 tries"; exit 1; }; echo "READY. Next: the two recordings."
sleep 3; old=$(vol); date > "$L"
{ echo "volume at the start: $old, muted: $(LC_ALL=C pactl get-source-mute "$src")"; LC_ALL=C pactl list sources | grep -A60 "Name: $src" | grep -E 'Volume|Sample Spec|Active Port' | head -4
  for t in $(busctl tree org.bluez --list | grep -E 'dev_.*/fd[0-9]+$'); do echo "$t volume $(busctl get-property org.bluez "$t" org.bluez.MediaTransport1 Volume 2>&1)"; done; } | tee -a "$L" | head -1
n=0; for v in "$old" 100%; do n=$((n+1)); pactl set-source-volume "$src" "$v"; sleep 2; echo; echo "PART $n of 2, microphone volume $(vol): speak now, for 12 seconds"
  rm -f "$O/volume-$n.wav"; timeout -s INT 12 pw-record --target "$src" --rate 32000 --channels 1 --format s16 "$O/volume-$n.wav"; echo "  stop"
  { echo "part $n at $(vol):"; python3 -I "$D/mic-level.py" "$O/volume-$n.wav" || echo "nothing recorded"; } 2>&1 | tee -a "$L"; done
