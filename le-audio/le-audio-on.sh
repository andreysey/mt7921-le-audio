#!/usr/bin/env bash
# Makes LE Audio available. Undo with le-audio-off.sh
# --le-only: also turns classic Bluetooth off (only if the normal way fails)
set -u; . "$(dirname "$(readlink -f "$0")")/common.sh"
LE_ONLY=; [ "${1:-}" = --le-only ] && LE_ONLY=1
[ ! -e "$BACKUP" ] || { echo "LE Audio is already on (backup exists). Use le-audio-off.sh first."; exit 1; }
echo "This makes LE Audio available. Bluetooth restarts, so Bluetooth devices disconnect for a moment."
[ -z "$LE_ONLY" ] || echo "LE ONLY: classic Bluetooth is turned OFF for the whole laptop, and $NAME must be paired again."
read -rp "Continue? [y/N] " a; [ "$a" = y ] || { echo "Nothing changed."; exit 0; }
tmp=$(mktemp); trap 'rm -f "$tmp"' EXIT
make_conf "$CONF" > "$tmp" || { echo "Unexpected settings file, nothing changed."; exit 1; }
$SUDO cp -p "$CONF" "$BACKUP" || { echo "No backup made, nothing changed."; exit 1; }
if ! install_conf "$tmp"; then echo "Writing failed, putting the old settings back."; $SUDO mv "$BACKUP" "$CONF"; exit 1; fi
[ -n "${DRY:-}" ] && exit 0
[ -z "$LE_ONLY" ] || forget
restart_bt || { echo "Bluetooth did not restart. Run le-audio-off.sh to go back."; exit 1; }
if [ -n "$LE_ONLY" ]; then echo "Done. Pair the headphones again in KDE, then run ~/le-audio/le-audio-check.sh"
else echo "Done. Now run: ~/le-audio/headphones.sh le"; fi
