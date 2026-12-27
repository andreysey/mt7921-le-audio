#!/usr/bin/env bash
# Gives the Bluetooth chip back to the laptop if a test did not do it, then reconnects the headphones over LE Audio.
pgrep -f 'name btreal' >/dev/null && { echo "A test is still running. Stop it first."; exit 1; }
for x in /sys/bus/usb/devices/*; do [ "$(cat $x/idVendor 2>/dev/null)$(cat $x/idProduct 2>/dev/null)" = 13d33563 ] && c=$x; done
[ -n "${c:-}" ] || { echo "Bluetooth chip not found. Shut the laptop down completely and start it again."; exit 1; }
if [ -L /run/systemd/system/bluetooth.service ]; then echo "Your password is needed to allow Bluetooth again."; sudo systemctl unmask --runtime bluetooth && sudo systemctl start bluetooth || exit 1; fi
if [ ! -e "$c:1.0/driver" ]; then echo "Your password is needed to attach the Bluetooth driver again."; echo "$(basename $c):1.0" | sudo tee /sys/bus/usb/drivers_probe >/dev/null || exit 1; fi
for _ in $(seq 30); do bluetoothctl show 2>/dev/null | grep -q 'Powered: yes' && break; sleep 1; bluetoothctl power on >/dev/null 2>&1; done
bluetoothctl show 2>/dev/null | grep -q 'Powered: yes' && echo "Bluetooth is on." || { echo "Bluetooth did not start. Tell Claude."; exit 1; }
systemctl --user restart wireplumber; sleep 5; timeout 120 ~/le-audio/headphones.sh le | grep RESULT || echo "Headphones did not connect. Turn them off and on, then run ~/le-audio/headphones.sh le"
