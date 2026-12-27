#!/usr/bin/env bash
# Puts the old Bluetooth settings back.
set -u; . "$(dirname "$(readlink -f "$0")")/common.sh"
[ -e "$BACKUP" ] || { echo "No backup found, LE Audio was not turned on with these scripts. Nothing changed."; exit 1; }
was_le=; grep -q "^ControllerMode = le" "$CONF" && was_le=1
[ -n "${DRY:-}${was_le}" ] || prefer bredr || echo "Could not set the headphones back to classic. If they connect without sound later, pair them again."
install_conf "$BACKUP" && cmp -s "$BACKUP" "$CONF" || { echo "Could not restore. The backup is still in $BACKUP"; exit 1; }
$SUDO rm "$BACKUP"
[ -n "${DRY:-}" ] || rm -f ~/.config/wireplumber/wireplumber.conf.d/5[12]-jbl-*.conf
[ -n "${DRY:-}" ] && exit 0
[ -z "$was_le" ] || forget
[ -n "${DRY:-}" ] || systemctl --user restart wireplumber
restart_bt || { echo "Settings are restored, but Bluetooth did not restart. Restart the laptop."; exit 1; }
echo "Old settings are back. Connect the headphones in KDE; pair them again only if they are missing or silent."
