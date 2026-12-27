#!/usr/bin/env bash
# After login: if the headphones are connected but not on LE Audio, reconnect them over LE Audio once.
# Does nothing if they are off, already fine, or set to classic with "headphones.sh classic".
set -u; D="$(dirname "$(readlink -f "$0")")"; . "$D/common.sh"
[ "${1:-}" = now ] || sleep 20   # the login screen's own sound system has to stop first
say() { echo "$(date '+%F %T') $*"; }
bluetoothctl show | grep -q 00001850 || { say "LE Audio is off, nothing to do"; exit 0; }
a=$(address); [ -n "$a" ] || { say "headphones not paired"; exit 0; }
info=$(bluetoothctl info "$a")
grep -q '^\s*Connected: yes' <<<"$info" || { say "headphones not connected, nothing to do"; exit 0; }
grep -q 'PreferredBearer: le' <<<"$info" || { say "headphones are set to classic, nothing to do"; exit 0; }
"$D/le-audio-check.sh" | grep -q 'LE Audio is in use' && { say "already on LE Audio"; exit 0; }
for i in 1 2; do
  "$D/headphones.sh" le >/dev/null 2>&1
  "$D/le-audio-check.sh" | grep -q 'LE Audio is in use' && { say "switched to LE Audio (try $i)"; exit 0; }
done
say "could not switch to LE Audio"; exit 1
