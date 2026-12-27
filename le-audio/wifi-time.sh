#!/usr/bin/env bash
# Watches Wi-Fi speed over time on one LE Audio connection, playing silence.
# Usage: wifi-time.sh SECONDS   (does not reconnect; prints: seconds, Mbit/s, router ms, state)
. "$(dirname "$(readlink -f "$0")")/common.sh"
HERE=$(dirname "$(readlink -f "$0")"); n=${1:-90}; gw=$(ip route | awk '/^default/{print $3;exit}'); w=$XDG_RUNTIME_DIR/wt-$$.wav
python3 -c "
import wave,sys;w=wave.open(sys.argv[1],'wb');w.setnchannels(2);w.setsampwidth(2);w.setframerate(48000);w.writeframes(bytes(48000*4*int(sys.argv[2])))" "$w" $((n+5))
s=$(pactl list short sinks | awk '/bluez/{print $2}' | head -1); [ -n "$s" ] || { echo "no headphone output"; rm -f "$w"; exit 1; }
pw-play --target "$s" "$w" & p=$!; trap 'kill $p 2>/dev/null; rm -f "$w"' EXIT; t0=$SECONDS; sleep 2
while [ $((SECONDS-t0)) -lt "$n" ]; do
 t=$((SECONDS-t0)); d=$(curl -s -m 3 -o /dev/null -w '%{speed_download}' https://fsn1-speed.hetzner.com/100MB.bin); r=$(ping -c 5 -i 0.2 -q -W1 "$gw" | awk -F/ 'END{print $5}')
 st=$(for x in $(busctl tree org.bluez --list | grep -E 'pac_.*fd'); do busctl get-property org.bluez "$x" org.bluez.MediaTransport1 State 2>/dev/null | cut -d'"' -f2; busctl get-property org.bluez "$x" org.bluez.MediaTransport1 QoS 2>/dev/null | grep -oE 'Retransmissions" . [0-9]+' | awk '{print "rtn" $3}'; done | tr '\n' ' ')
 b=$(python3 -I "$HERE/bt-signal.py" 2>/dev/null | sed -E 's/.*signal \[([^]]*)\].*/\1/')
 awk -v b="$b" -v t=$t -v d="$d" -v r="$r" -v s="$st" 'BEGIN{printf "%3ss %6.1f Mbit/s  router %6.1f ms  headphones %s dBm  %s\n",t,d*8/1e6,r,b,s}'; sleep 1; done
