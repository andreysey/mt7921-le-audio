CONF=${CONF:-/etc/bluetooth/main.conf}
BACKUP=${BACKUP:-/etc/bluetooth/main.conf.before-le-audio}
NAME="JBL Tune 670NC"
SUDO=${SUDO-sudo}
make_conf() { # prints the settings from file $1 with LE Audio turned on; LE_ONLY=1 also turns classic Bluetooth off
  awk -v le="${LE_ONLY:-}" '
    function put() { if (le) print "ControllerMode = le"; print "Experimental = true"
      print "# LL privacy (Bazzite default) and ISO socket (needed for LE Audio)"
      print "KernelExperimental = 15c0a148-c273-11ea-b3de-0242ac130004,6fbaf188-05e0-496a-9885-d6ddfdb4e03e" }
    /^[ \t]*(ControllerMode|Experimental|KernelExperimental)[ \t]*=/ { next }
    { print } /^\[General\]/ && !d { put(); d=1 } END { if (!d) exit 1 }' "$1"
}
install_conf() { $SUDO install -m 644 "$1" "$CONF" && { [ -z "$SUDO" ] || $SUDO restorecon "$CONF"; }; }
address() { bluetoothctl devices Paired | grep -F "$NAME" | awk '{print $2}' | head -1; }
forget() {
  local a; a=$(address); [ -n "$a" ] || return 0
  bluetoothctl remove "$a" >/dev/null && echo "Old pairing of $NAME removed."
}
prefer() { # le or bredr, headphones only. BlueZ offers this setting only while they are disconnected
  local a p i; a=$(address); [ -n "$a" ] || return 1; p=$(device_path "$a"); [ -n "$p" ] || return 1
  timeout 15 bluetoothctl disconnect "$a" >/dev/null
  for i in 1 2 3 4 5 6 7 8; do
    busctl set-property org.bluez "$p" org.bluez.Device1 PreferredBearer s "$1" 2>/dev/null && return 0; sleep 1
  done; return 1
}
device_path() { # the adapter can come back as hci1 after a chip reset
  busctl tree org.bluez --list | grep -E "^/org/bluez/hci[0-9]+/dev_${1//:/_}$" | head -1; }
restart_bt() { $SUDO systemctl restart bluetooth && sleep 4 && bluetoothctl power on >/dev/null; }
