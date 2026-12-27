#!/usr/bin/env bash
# Tries one LE Audio setting and measures Wi-Fi 4 times. Usage: wifi-try.sh "label" 'key = value' ...
# The setting is written to 53-jbl-try.conf (own file, removed with: wifi-try.sh --clear)
here=$(dirname "$(readlink -f "$0")"); . "$here/common.sh"; f=~/.config/wireplumber/wireplumber.conf.d/53-jbl-try.conf
[ "$1" = --clear ] && { rm -f "$f"; echo cleared; exit; }
label=$1; shift; a=$(address)
{ echo "monitor.bluez.rules = [ { matches = [ { device.name = \"bluez_card.${a//:/_}\" } ]"; echo "  actions = { update-props = {"; printf '    %s\n' "$@"; echo "  } } } ]"; } > "$f"
systemctl --user restart wireplumber; sleep 2
timeout 60 "$here/headphones.sh" le 2>&1 | grep -E 'RESULT|not' 
for i in 1 2 3 4; do "$here/wifi-measure.sh" "$label $i"; done
