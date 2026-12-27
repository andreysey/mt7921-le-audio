#!/usr/bin/env bash
# Builds root.img: test system + both drivers + firmware
set -e; cd "$(dirname "$(readlink -f "$0")")"; mkdir -p mods; rm -f mods/*
R=$PWD/../root; KV=7.4.0-59.fc46.x86_64
l(){ modprobe -C /dev/null -d "$R" -S $KV --show-depends "$1" | awk '/^insmod/{print $2}'; }
{ l 9pnet_virtio; l 9p; } | awk '!s[$0]++' > $PWD/.9p.$$; l btusb > $PWD/.bt.$$
for x in 9p bt; do while read -r m; do cp "$m" mods/; basename "$m"; done < $PWD/.$x.$$ > mods/$x.list; rm $PWD/.$x.$$; done
strip --strip-debug -o mods/bluetooth-patched.ko ../patched/bluetooth.ko; strip --strip-debug -o mods/bluetooth-original.ko ../orig/bluetooth.ko
cp ~/le-audio/firmware-20261207/BT_RAM_CODE_MT7961_1_2_hdr.bin mods/fw.bin; chmod +x guest-init
podman rm -f btimg74 >/dev/null 2>&1 || true; podman create --name btimg74 localhost/bt-real >/dev/null; rm -f root.img
podman unshare bash -c 'set -e; r=$(podman mount btimg74); mkdir -p $r/mods $r/lib/firmware/mediatek; cp mods/* $r/mods/; mv $r/mods/fw.bin $r/lib/firmware/mediatek/BT_RAM_CODE_MT7961_1_2_hdr.bin; cp guest-init guest.sh $r/; truncate -s 1500M root.img; mkfs.ext4 -q -d $r root.img; podman umount btimg74 >/dev/null'
podman rm btimg74 >/dev/null; ls -lhs root.img
