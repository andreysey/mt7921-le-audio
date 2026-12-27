#!/usr/bin/env bash
# Builds orig/ and patched/ for kernel 7.4.0-59.fc46.x86_64 in a container
cd "$(dirname "$(readlink -f "$0")")"; nice podman run --rm --network none --security-opt label=disable -v $PWD:$PWD -w $PWD localhost/bt-build74 bash -c 'for d in orig patched; do make -s -j6 -C $PWD/root/usr/src/kernels/7.4.0-59.fc46.x86_64 M=$PWD/$d W=1 modules > $d.log 2>&1 & done; wait'
for d in orig patched; do ls -l $d/bluetooth.ko | awk '{print $5,$9}'; grep -E 'error|warning:|cannot open' $d.log | grep -v pahole | sort -u | head -4; done
