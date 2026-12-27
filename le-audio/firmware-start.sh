#!/bin/sh
# Runs early at every start. Uses the test Bluetooth firmware only while it is newer than Bazzite's own.
T=${T:-/etc/le-audio-firmware}; B=${B:-/usr/lib/firmware/mediatek}; P=${P:-/sys/module/firmware_class/parameters/path}
F=BT_RAM_CODE_MT7961_1_2_hdr.bin
ours=$(head -c 14 "$T/mediatek/$F")
if [ -e "$B/$F.xz" ]; then theirs=$(xz -dc "$B/$F.xz" 2>/dev/null | head -c 14)
elif [ -e "$B/$F.zst" ]; then theirs=$(zstd -dc "$B/$F.zst" 2>/dev/null | head -c 14)
else theirs=$(head -c 14 "$B/$F"); fi
case "$ours$theirs" in *[!0-9]*) echo "Cannot read the firmware dates, using Bazzite's firmware"; exit 0 ;; esac
[ ${#ours} -eq 14 ] && [ ${#theirs} -eq 14 ] || { echo "Cannot read the firmware dates, using Bazzite's firmware"; exit 0; }
if [ "$ours" -gt "$theirs" ]; then printf %s "$T" > "$P" && echo "Using test firmware $ours (Bazzite has $theirs)"
else echo "Bazzite's firmware $theirs is as new or newer, using it. The test firmware can be removed."; fi
