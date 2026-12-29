#!/usr/bin/env bash
# Adds the MediaTek Wi-Fi firmware of 7 December 2026 to the firmware-always.sh setup.
#   firmware-wifi.sh            add it (takes effect after a full shutdown)
#   firmware-wifi.sh --remove   back to Bazzite's Wi-Fi firmware (works without internet)
set -u; D="$(dirname "$(readlink -f "$0")")"; S="$D/firmware-wifi-new"; T=/etc/le-audio-firmware/mediatek
A=WIFI_RAM_CODE_MT7961_1.bin; B=WIFI_MT7961_patch_mcu_1_2_hdr.bin
if [ "${1:-}" = --remove ]; then sudo rm -f "$T/$A" "$T/$B"
  if [ -e "$T/$A" ] || [ -e "$T/$B" ]; then echo "The files are still there."; exit 1; fi
  echo "Removed. Now SHUT DOWN (no restart), wait 10 seconds and turn the laptop on."; exit; fi
[ $# -eq 0 ] || { echo "Use: firmware-wifi.sh [--remove]"; exit 1; }
[ -f /etc/le-audio-firmware/start.sh ] && [ -d "$T" ] || { echo "Run firmware-always.sh first."; exit 1; }
(cd "$S" && sha256sum --status -c - <<X
2a4718927c29a557463a42b7cb79172dac985bf4a2d9889c61c8c1defece48b8  $A
66adf9aef58a44ae8d3b572f81eb8d9c7ca7a67e72d2367ae9c2972a080d7935  $B
X
) || { echo "The firmware files are missing or damaged, nothing changed."; exit 1; }
set -e
sudo install -m 644 "$S/$A" "$S/$B" "$T/"; sudo chcon -t lib_t "$T/$A" "$T/$B"
echo "Ready. Now SHUT DOWN (no restart), wait 10 seconds and turn the laptop on."
echo "If Wi-Fi does not work afterwards: ~/le-audio/firmware-wifi.sh --remove, then shut down again."
