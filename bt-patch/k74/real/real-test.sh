#!/usr/bin/env bash
# Tests the Bluetooth driver patch on the real chip inside a virtual machine.
# This copy uses Linux 7.4.
# Usage: real-test.sh patched|original|both [ROUNDS] [BLOCKS]
#   both = switches between original and patched, BLOCKS times each (default 40 rounds, 3 blocks: about 40 minutes)
# LOAD=1 adds a download (about 100 MB per round)
D=$(dirname "$(readlink -f "$0")"); V=${1:-both}; R=${2:-40}; B=${3:-3}; EVENTS=${EVENTS:-20}; [ "$V" = both ] && L="original patched" || { L=$V; B=${3:-1}; }; out=$D/result-$V-$(date +%H%M%S); case $V in patched|original|both) ;; *) echo "Use: real-test.sh both"; exit 1 ;; esac
mkdir -p -m 700 "$out/conf"; cp /etc/bluetooth/main.conf ~/.config/wireplumber/wireplumber.conf.d/5[12]-jbl-*.conf "$out/conf/"; load=; usb=
end(){ trap - EXIT; trap '' INT TERM HUP; [ -n "$load" ] && kill $load 2>/dev/null; podman kill "btreal74-$$" >/dev/null 2>&1; touch "$out/vm-ended"
 if [ -z "${NOUSB:-}" ]; then echo "Giving Bluetooth back to the laptop..."; for _ in $(seq 30); do [ -e "$out/returned" ] && break; sleep 1; done
  [ -e "$out/returned" ] && sleep 5 && systemctl --user restart wireplumber && sleep 5 && { timeout 90 ~/le-audio/headphones.sh le | grep RESULT || echo "Headphones did not come back. Turn them off and on, then run ~/le-audio/headphones.sh le"; }; fi
 chmod 700 "$out"; rm -rf "$out/vm-ended" "$out/returned" "$out/lent" "$out/conf"; [ -d "$out/keys" ] && echo "WARNING: key copy left in $out/keys"; echo "Saved in $out. Tell Claude: done"; exit; }
if [ -n "${NOUSB:-}" ]; then touch "$out/nousb"; trap end EXIT; else
 echo "Stop music and calls. Headphones on and nearby. The laptop's Bluetooth is OFF during the test (other Bluetooth devices too)."
 echo "Your password is needed to lend the Bluetooth chip to the virtual machine."; sudo -v || exit 1
 pgrep -f "bt-patch/.*lend.sh" >/dev/null && { echo "Another test is still running. Wait until it has finished."; exit 1; }
 trap end EXIT; sudo bash "$D/lend.sh" "$out" "$(id -u)" $$ $((B*2*(R*25+240)+120)) & for _ in $(seq 20); do [ -e "$out/lent" ] && break; sleep 1; done; [ -e "$out/lent" ] || { echo "Could not lend the chip."; exit 1; }
 usb="-device usb-host,hostdevice=$(cat "$out/lent")"
 [ -n "${LOAD:-}" ] && { ( while :; do curl -s -m 9 -o /dev/null https://fsn1-speed.hetzner.com/100MB.bin; sleep 3; done ) & load=$!; }; fi
trap 'exit 1' INT TERM HUP
vm(){ timeout $((R*25+240)) podman run --rm --name "btreal74-$$" --device /dev/kvm --security-opt label=disable --network none -v /dev/bus/usb:/dev/bus/usb -v "$out":/w -v "$D/root.img":/root.img:ro -v $D/../root/lib/modules/7.4.0-59.fc46.x86_64/vmlinuz:/vmlinuz:ro localhost/qemu-vm:latest qemu-system-x86_64 -enable-kvm -cpu host -m 1536 -smp 4 -nographic -no-reboot -kernel /vmlinuz -drive file=/root.img,format=raw,if=virtio,snapshot=on -append "console=ttyS0 quiet loglevel=1 root=/dev/vda rw init=/guest-init bt.variant=$1 bt.tag=$2 bt.rounds=$R bt.events=$EVENTS" -virtfs local,path=/w,mount_tag=w,security_model=none -device qemu-xhci $usb < /dev/null 2>&1 | stdbuf -o0 tr -d '\r' | sed -u 's/\x1bc//g;s/\x1b\[[0-9;?]*[a-zA-Z]//g' | sed -u 's/^.*driver:/driver:/' | grep --line-buffered -E '^ *(driver:|firmware:|round|connected|crashes|restarting|did not|could not|lost|Summary|kernel prob|NO |INSMOD|software|headphones|qemu)|libusb|panic'; }
for b in $(seq "$B"); do for v in $L; do echo "== block $b of $B, $v driver, $(date +%H:%M)"; vm "$v" "$b-$v" & w=$!; n=0
 # in the background, so that Ctrl+C works at once; a machine that cannot shut down is ended 25 s after its summary
 while kill -0 $w 2>/dev/null; do sleep 1 & wait $!; grep -qs "^kernel problems" "$out/$b-$v/result.txt" && n=$((n+1)); [ $n = 25 ] && { echo "(virtual machine did not shut down, ending it)"; podman kill "btreal74-$$" >/dev/null 2>&1; }; done; sleep 3; done; done
echo; echo "== all together"; for v in $L; do cat "$out"/*-$v/result.txt | awk -v v=$v '/^round/{n++} /opened, closed/&&!/NOT/{g++} /Remove CIG refused [1-9]/{f++} /caught by patch [1-9]/{c++} /CRASH [1-9]|8 s later: [1-9]/{x++} /did not recover|lost the/{l++} END{printf "%s: %d rounds, %d good, caught by patch %d, refused commands %d, crashes %d, not recovered %d\n",v,n,g,c,f,x,l}'; done
