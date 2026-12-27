#!/usr/bin/env bash
# wifi-updown.sh "label" [none]: 2 rounds of download, upload, router delay while playing silence
. "$(dirname "$(readlink -f "$0")")/common.sh"; gw=$(ip route | awk '/^default/{print $3;exit}'); w=$XDG_RUNTIME_DIR/ud-$$.wav; p=
if [ "${2:-}" != none ]; then python3 -c "
import wave,sys;w=wave.open(sys.argv[1],'wb');w.setnchannels(2);w.setsampwidth(2);w.setframerate(48000);w.writeframes(bytes(48000*4*40));w.close()" "$w"
s=$(pactl list short sinks | awk '/bluez/{print $2}' | head -1); [ -n "$s" ] || { echo "$1: no headphone output"; exit 1; }; pw-play --target "$s" "$w" & p=$!; sleep 3; fi
for i in 1 2; do d=$(curl -s -m 5 -o /dev/null -w '%{speed_download}' https://fsn1-speed.hetzner.com/100MB.bin); u=$(head -c 30000000 /dev/zero | curl -s -m 5 -o /dev/null -w '%{speed_upload}' --data-binary @- https://speed.cloudflare.com/__up); r=$(ping -c 10 -i 0.2 -q -W1 "$gw" | awk -F/ '/rtt/{print $5}'); awk -v l="$1" -v d=$d -v u=$u -v r="$r" 'BEGIN{printf "%-24s down %6.1f  up %6.1f Mbit/s  router %s ms\n",l,d*8/1e6,u*8/1e6,r}'; done
q=$(for t in $(busctl tree org.bluez --list | grep -E '/fd[0-9]+$'); do echo "$(busctl get-property org.bluez $t org.bluez.MediaTransport1 State | cut -d'"' -f2) $(busctl get-property org.bluez $t org.bluez.MediaTransport1 QoS 2>/dev/null | grep -oE '"(Interval|SDU|Retransmissions)" . [0-9]+' | awk '{print $3}' | tr '\n' '/')"; done | tr '\n' ' '); echo "    [$(iw dev wlp2s0 link | awk '/freq/{print $2}') MHz, transports: $q]"
[ -n "$p" ] && kill $p 2>/dev/null; rm -f "$w"
