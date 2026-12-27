#!/usr/bin/env bash
# Newer MediaTek Bluetooth firmware at every start.
#   firmware-always.sh            turn on
#   firmware-always.sh --status   show what is in use
#   firmware-always.sh --remove   remove everything
set -u; D="$(dirname "$(readlink -f "$0")")"
F=BT_RAM_CODE_MT7961_1_2_hdr.bin; T=/etc/le-audio-firmware; S=le-audio-firmware.service; U=/etc/systemd/system/$S
case ${1:-} in
--status)
  echo "Startup service: $(systemctl is-enabled $S 2>/dev/null || echo 'not installed')"
  journalctl -b -u $S -o cat --no-pager 2>/dev/null | grep -i firmware | grep -v systemd | tail -2
  echo "Loaded in the chip: $(journalctl -k -b --no-pager | grep 'Bluetooth: hci' | grep -o 'Build Time: [0-9]*' | tail -1)"; exit ;;
--remove)
  sudo systemctl disable $S 2>/dev/null
  sudo rm -f "$U" "$T/mediatek/$F" "$T/start.sh" "$T/once"; sudo rmdir "$T/mediatek" "$T" 2>/dev/null; sudo systemctl daemon-reload
  if [ ! -e "$U" ] && [ ! -e "$T" ]; then echo "Removed. Shut the laptop down fully to return to Bazzite's firmware."; else echo "Something is left in $T or $U"; exit 1; fi; exit ;;
"") ;;
*) echo "Use: firmware-always.sh [--status | --remove]"; exit 1 ;;
esac
[ "$(sha256sum "$D/firmware-20261207/$F" | cut -c1-16)" = 9005c275a688648a ] || { echo "The firmware file is missing or damaged, nothing changed."; exit 1; }
echo "Every start will use the MediaTek Bluetooth firmware of 7 December 2026,"
echo "until Bazzite includes the same or a newer version. Bazzite's files are not changed."
read -rp "Continue? [y/N] " a; [ "$a" = y ] || { echo "Nothing changed."; exit 0; }
set -e
sudo install -D -m 644 "$D/firmware-20261207/$F" "$T/mediatek/$F"
sudo install -m 644 "$D/firmware-start.sh" "$T/start.sh"
sudo rm -f "$T/once"
sudo chcon -R -t lib_t "$T"
sudo install -m 644 "$D/le-audio-firmware-always.service" "$U"; sudo restorecon "$U"
sudo systemctl daemon-reload; sudo systemctl enable $S
echo "Ready. It takes effect the next time the laptop starts."
