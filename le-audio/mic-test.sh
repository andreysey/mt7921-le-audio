#!/usr/bin/env bash
# Microphone test over LE Audio, no call needed. Recordings stay on this laptop.
set -u; D="$(dirname "$(readlink -f "$0")")"; . "$D/common.sh"
a=$(address); [ -n "$a" ] || { echo "$NAME is not paired."; exit 1; }
card=bluez_card.${a//:/_}; O="$D/recordings"; mkdir -p "$O"; chmod 700 "$O"
"$D/le-audio-check.sh" | grep -q 'LE Audio is in use' || { echo "LE Audio is not in use. Run ~/le-audio/headphones.sh le first."; exit 1; }
cur=$(journalctl -k -b -n 1 --show-cursor --no-pager | sed -n 's/^-- cursor: //p')
crashed() { journalctl -k --after-cursor "$cur" --no-pager | grep -E 'hci[0-9].*(coredump|tx timeout|unknown connection handle)|Resetting again|usb 3-2: reset' | head -3 | grep .; }
back() { trap - EXIT; echo "Switching back to the music profile..."; pactl set-card-profile "$card" bap-sink 2>/dev/null; sleep 4
  if crashed; then echo "RESULT: the Bluetooth chip had errors (see above)"; else echo "RESULT: no chip errors"; fi; "$D/le-audio-check.sh" | tail -1; }
trap back EXIT; trap 'exit 1' INT TERM
echo "Pause your music and save open work: a crash can interrupt Bluetooth and Wi-Fi."
read -rp "Press Enter to start... "
pactl set-card-profile "$card" bap-duplex || exit 1
src=; for i in 1 2 3 4 5 6 7 8 9 10; do src=$(pactl list short sources | awk '/bluez_input/{print $2; exit}'); [ -n "$src" ] && break; sleep 1; done
[ -n "$src" ] || { echo "The headphones' microphone did not appear."; exit 1; }
rec() { # seconds, file
  rm -f "$2"; timeout -s INT "$1" pw-record --target "$src" --rate 32000 --channels 1 --format s16 "$2" & local p=$! i
  for ((i = $1; i > 0; i -= 5)); do printf '\r  recording, %3d s left ' "$i"; sleep 5; crashed && break; done; wait $p; echo
  python3 -I "$D/mic-level.py" "$2" || echo "  Nothing usable was recorded."; }
echo; echo "PART 1: speak normally for 20 seconds"; rec 20 "$O/voice.wav"; crashed && exit 1
echo "  Playing it back, listen now..."; timeout 30 pw-play "$O/voice.wav"; crashed && exit 1
echo; echo "PART 2: start your music at low volume. You will record 2 minutes with music playing."
read -rp "Music is playing? Press Enter, then speak now and then... "; rec 120 "$O/voice-with-music.wav"; crashed && exit 1
read -rp "Pause the music and press Enter to hear the first 30 seconds... "; timeout 30 pw-play "$O/voice-with-music.wav"
echo "Recordings: $O"
