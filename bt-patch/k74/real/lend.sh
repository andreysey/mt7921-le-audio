#!/usr/bin/env bash
# Runs as root: lends the Bluetooth chip to the test and takes it back. Usage: lend.sh DIR UID PID SECONDS
d=$1 u=$2 pid=$3; umask 077
dev(){ for x in /sys/bus/usb/devices/*; do [ "$(cat $x/idVendor 2>/dev/null)$(cat $x/idProduct 2>/dev/null)" = 13d33563 ] && { echo $x; return; }; done; }
node(){ x=$(dev); [ -n "$x" ] && printf '/dev/bus/usb/%03d/%03d' "$(cat $x/busnum)" "$(cat $x/devnum)"; }
back(){ trap - EXIT; for _ in $(seq 90); do [ -e "$d/vm-ended" ] || ! kill -0 $pid 2>/dev/null && break; sleep 1; done
 rm -rf "$d/keys"; n=$(node); [ -n "$n" ] && setfacl -b "$n"; x=$(dev); if [ -n "$x" ]; then for i in $x/*:1.*; do [ -e "$i/driver" ] || echo "$(basename $i)" > /sys/bus/usb/drivers_probe; done; fi 2>/dev/null
 sleep 2; systemctl unmask --runtime bluetooth >/dev/null 2>&1; systemctl start bluetooth; touch "$d/returned"; chown $u "$d/returned"; }
trap back EXIT; trap 'exit 1' INT TERM HUP
# blocked until the end of the test, otherwise the desktop starts it again twice a second
systemctl mask --runtime bluetooth >/dev/null 2>&1; systemctl stop bluetooth; mkdir "$d/keys"
for a in /var/lib/bluetooth/*:*; do j=$(grep -ls '^Name=JBL Tune 670NC' "$a"/*/info | head -1); [ -n "$j" ] || continue; b=$d/keys/$(basename "$a"); mkdir -p "$b/cache"; cp "$a/settings" "$b/" 2>/dev/null; cp -r "$(dirname "$j")" "$b/"; cp "$a/cache/$(basename "$(dirname "$j")")" "$b/cache/" 2>/dev/null; done
chown -R $u "$d/keys"; n=$(node); [ -n "$n" ] && setfacl -m "u:$u:rw" "$n" && echo "$n" > "$d/.lent" && chown "$u" "$d/.lent" && mv "$d/.lent" "$d/lent"
while [ ! -e "$d/vm-ended" ] && kill -0 $pid 2>/dev/null && [ $SECONDS -lt ${4:-1800} ]; do n=$(node); [ -n "$n" ] && setfacl -m "u:$u:rw" "$n"; systemctl is-active -q bluetooth && systemctl stop bluetooth; sleep 0.5; done
