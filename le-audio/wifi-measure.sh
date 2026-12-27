#!/usr/bin/env bash
# Measures Wi-Fi while the headphones play silence. Usage: wifi-measure.sh "label" [none]
. "$(dirname "$(readlink -f "$0")")/common.sh"
gw=$(ip route | awk '/^default/{print $3;exit}'); w=$XDG_RUNTIME_DIR/wm-$$.wav; p=
if [ "${2:-}" != none ]; then
  python3 -c "
import wave,sys;w=wave.open(sys.argv[1],'wb');w.setnchannels(2);w.setsampwidth(2);w.setframerate(48000);w.writeframes(bytes(48000*4*16));w.close()" "$w"
  s=$(pactl list short sinks | awk '/bluez/{print $2}' | head -1); [ -n "$s" ] || { echo "$1: no headphone output"; exit 1; }
  timeout 30 pw-play --target "$s" "$w" & p=$!; sleep 4
fi
q=$(for t in $(busctl tree org.bluez --list | grep -E 'pac_.*fd'); do st=$(busctl get-property org.bluez "$t" org.bluez.MediaTransport1 State | cut -d'"' -f2); echo "$(basename "$t")=$st $(busctl get-property org.bluez "$t" org.bluez.MediaTransport1 QoS | grep -oE '"(Interval|Latency|SDU|Retransmissions)" . [0-9]+' | awk '{gsub(/"/,"",$1);printf "%s:%s ",$1,$3}')"; done | head -1)
d=$(curl -s -m 7 -o /dev/null -w '%{http_code} %{speed_download}' https://fsn1-speed.hetzner.com/100MB.bin)
r=$(ping -c 12 -i 0.2 -q "$gw" | awk -F/ 'END{print $5}')
echo "$1 | $(awk '{printf "http %s, %.1f Mbit/s", $1, $2*8/1e6}' <<<"$d") | router ${r} ms | $q"
[ -n "$p" ] && { kill $p 2>/dev/null; wait $p 2>/dev/null; }; rm -f "$w"
