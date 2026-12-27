#!/usr/bin/env bash
# Guided test: does LE Audio slow Wi-Fi when the headphones' signal is weak, and do fewer repeats help?
# Usage: wifi-distance-test.sh   (about 4 minutes; plays silence)
D=$(dirname "$(readlink -f "$0")"); . "$D/common.sh"; f=~/.config/wireplumber/wireplumber.conf.d/53-jbl-try.conf
log=$D/wifi-distance-$(date +%H%M%S).txt; ROUNDS=${ROUNDS:-"13 5 13 5"}; SECS=${SECS:-25}
back(){ rm -f "$f"; systemctl --user restart wireplumber; sleep 5; for i in 1 2; do timeout 60 "$D/headphones.sh" le 2>&1 | grep "is in use" && return; done; echo "LE Audio did not come back; run ~/le-audio/headphones.sh le"; }
trap 'echo; echo "Putting the normal settings back..."; back; echo "Saved in $log. Tell Claude: done"' EXIT; trap 'exit 1' INT TERM
echo "Stop any music first. Leave the headphones switched on."
echo "Now put them in ANOTHER ROOM (about 5-8 m away), leave the laptop here, then press Enter."
[ -n "${NOWAIT:-}" ] || read -r
echo "Signal now: $(python3 -I "$D/bt-signal.py")" | tee "$log"
for r in $ROUNDS; do
  [ "$r" = 13 ] && p=48_5_2 || p=48_5_1; a=$(address)
  printf 'monitor.bluez.rules = [ { matches = [ { device.name = "bluez_card.%s" } ]\n actions = { update-props = { bluez5.bap.preset = "%s"\n bluez5.bap.rtn = %s } } } ]\n' "${a//:/_}" $p "$r" > "$f"
  systemctl --user restart wireplumber; sleep 5; ok=
  for try in 1 2 3; do timeout 60 "$D/headphones.sh" le 2>&1 | grep -q "LE Audio is in use" && { ok=1; break; }; sleep 3; done
  [ -n "$ok" ] || { echo "== $r repeats: could not connect over LE Audio, skipped" | tee -a "$log"; continue; }
  echo "== $r repeats $(date +%T)" | tee -a "$log"; "$D/wifi-time.sh" "$SECS" 2>&1 | tee -a "$log"
done
