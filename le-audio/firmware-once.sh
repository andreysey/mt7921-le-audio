#!/usr/bin/env bash
# Uses the newer MediaTek Bluetooth firmware for ONE start of the laptop.
#   firmware-once.sh            prepare it for the next start
#   firmware-once.sh --remove   remove everything again
set -u; D="$(dirname "$(readlink -f "$0")")"
F=BT_RAM_CODE_MT7961_1_2_hdr.bin; T=/etc/le-audio-firmware; U=/etc/systemd/system/le-audio-firmware.service
if [ "${1:-}" = --remove ]; then
  exec "$D/firmware-always.sh" --remove
  sudo systemctl disable le-audio-firmware.service 2>/dev/null
  sudo rm -f "$U" "$T/mediatek/$F" "$T/once"; sudo rmdir "$T/mediatek" "$T" 2>/dev/null; sudo systemctl daemon-reload
  [ ! -e "$U" ] && [ ! -e "$T" ] && echo "Removed. Shut the laptop down fully to return to Bazzite's firmware." || echo "Something is left in $T or $U"
  exit
fi
echo "9005c275a688648a" | grep -q "$(sha256sum "$D/firmware-20261207/$F" | cut -c1-16)" || { echo "The firmware file is damaged, nothing changed."; exit 1; }
echo "The next start of the laptop will use the MediaTek Bluetooth firmware of 7 December 2026."
echo "Starts after that use Bazzite's own firmware again. Bazzite's files are not changed."
read -rp "Continue? [y/N] " a; [ "$a" = y ] || { echo "Nothing changed."; exit 0; }
set -e
sudo install -D -m 644 "$D/firmware-20261207/$F" "$T/mediatek/$F"
sudo chcon -R -t lib_t "$T"
sudo install -m 644 "$D/le-audio-firmware.service" "$U"; sudo restorecon "$U"
sudo touch "$T/once"
sudo systemctl daemon-reload; sudo systemctl enable le-audio-firmware.service
echo "Ready. Now SHUT DOWN (no restart), wait 10 seconds and turn the laptop on."
