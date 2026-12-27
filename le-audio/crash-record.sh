#!/usr/bin/env bash
# Helper for crash-test.sh, runs as root: records Bluetooth traffic and saves chip crash dumps until the stop file appears.
# Usage: crash-record.sh DIR OWNER   (stops by itself after 15 minutes)
d=$1; o=$2; umask 077
btmon -w "$d/bluetooth.btsnoop" >/dev/null 2>&1 & p=$!; sleep 1
kill -0 $p 2>/dev/null && touch "$d/recording" || touch "$d/record-failed"
old=" $(ls /sys/class/devcoredump 2>/dev/null | tr '\n' ' ') "
while [ ! -e "$d/stop" ] && [ $SECONDS -lt 900 ]; do
  for c in /sys/class/devcoredump/devcd*; do n=$(basename "$c"); [ -r "$c/data" ] || continue
    case $old in *" $n "*) ;; *) cat "$c/data" > "$d/$n.coredump"; old="$old$n " ;; esac; done; sleep 1
done
kill -TERM $p 2>/dev/null; wait $p 2>/dev/null; chown "$o" "$d"/*.btsnoop "$d"/*.coredump "$d"/recording 2>/dev/null; touch "$d/finished"; chown "$o" "$d/finished"
