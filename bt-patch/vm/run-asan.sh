#!/usr/bin/env bash
# Runs BlueZ tests in a throwaway VM. Usage: run.sh NAME BLUETOOTH.KO DROPS TESTER 'filter1|filter2...'
# DROPS = how many CIS disconnect confirmations to lose before each test (0 = none, "" = module has no switch)
set -u; cd "$(dirname "$(readlink -f "$0")")"; n=$1 ko=$2 drops=$3 tester=$4 filters=$5; K=$(uname -r); w=$PWD/run-$n; rm -rf "$w"; mkdir -p "$w/mod"
i=0; { modprobe --show-depends bluetooth; modprobe --show-depends hci_vhci; } | awk '/^insmod/{print $2}' | awk '!s[$0]++' > "$w/list"
while read -r m; do i=$((i+1)); b=$(printf %02d $i)-$(basename "$m"); case $m in */bluetooth.ko*) strip --strip-debug -o "$w/mod/$b" "$ko" ;; *) cp "$m" "$w/mod/$b" ;; esac; done < "$w/list"
cat > "$w/init" <<X
#!/bin/sh
/bin/busybox --install -s /bin; mount -t proc p /proc; mount -t sysfs s /sys; mount -t devtmpfs d /dev; mount -t debugfs x /sys/kernel/debug 2>/dev/null
echo 1 > /proc/sys/kernel/panic; for m in /mod/*.ko*; do insmod \$m || echo "INSMOD FAILED \$m"; done
echo "module: \$(cat /sys/module/bluetooth/srcversion)"
while read -r f; do [ -n "$drops" ] && echo "$drops" > /sys/module/bluetooth/parameters/test_drop_cis
 [ -n "${ACL:-}" ] && echo "${ACL:-0}" > /sys/module/bluetooth/parameters/test_drop_acl
 echo "### \$f"; ASAN_OPTIONS=detect_leaks=0:abort_on_error=0 timeout ${TT:-45} /t/$tester \${f:+-p "\$f"} 2>/tmp/err | grep -E 'Passed|Failed|Timed out|Not Run|Total' | grep -vE '^Total.*: 0|^\$'; done < /filters
head -40 /tmp/err; echo "### kernel"; dmesg | grep -E 'CIS disconnect|TEST:|resetting|Opcode|BUG|WARNING|KASAN|Oops|general protection|refcount|Call Trace|blocked for|hung' | head -60
echo "### end"; poweroff -f
X
printf '%s\n' "$filters" | tr '|' '\n' > "$w/filters"; chmod +x "$w/init"
podman run --rm --device /dev/kvm --security-opt label=disable -v "$w":/w localhost/bt-tester-asan bash -c '
 set -e; r=/tmp/r; mkdir -p $r/{bin,proc,sys,dev,t,lib64,tmp,mod}; cp /usr/bin/busybox $r/bin/; ln -s busybox $r/bin/sh; cp /bluez/tools/'"$tester"' $r/t/
 ldd /bluez/tools/'"$tester"' | grep -oE "/[^ ]+" | while read -r l; do cp -L --parents "$l" $r/; done; [ -e $r/lib64/ld-linux-x86-64.so.2 ] || cp -L /lib64/ld-linux-x86-64.so.2 $r/lib64/
 cp /w/mod/* $r/mod/; cp /w/init $r/init; cp /w/filters $r/; cd $r; find . | cpio -o -H newc --quiet | gzip -1 > /w/initrd'
timeout "${LIMIT:-75}" podman run --rm --name "btvm-$n" --device /dev/kvm --security-opt label=disable --network none -v "$w":/w:ro -v /usr/lib/modules/$K/vmlinuz:/vmlinuz:ro localhost/qemu-vm:latest qemu-system-x86_64 -enable-kvm -cpu host -m 3000 -smp 2 -nographic -no-reboot -kernel /vmlinuz -initrd /w/initrd -append 'console=ttyS0 quiet loglevel=1 panic=1' 2>&1 | sed 's/\x1b\[[0-9;?]*[a-zA-Z]//g' | tr -d "\r" > "$w/out.txt"
sed -n '/module:/,$p' "$w/out.txt"
