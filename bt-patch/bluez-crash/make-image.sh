#!/usr/bin/env bash
# Builds root.img: the test system of ../real plus two BlueZ builds with memory checker
set -e; cd "$(dirname "$(readlink -f "$0")")"; mkdir -p bin
podman run --rm -v "$PWD/bin":/o:Z localhost/bluez-asan bash -c 'cp /bluez/src/bluetoothd /o/bluetoothd-release; cp /bluez-master/src/bluetoothd /o/bluetoothd-master; cp -L /usr/lib64/libasan.so.8 /o/'
podman rm -f btcrash >/dev/null 2>&1 || true; podman create --name btcrash localhost/bt-real >/dev/null; rm -f root.img; chmod +x guest-init
podman unshare bash -c 'set -e; r=$(podman mount btcrash); mkdir -p $r/mods $r/opt $r/lib/firmware/mediatek; cp ../real/mods/* $r/mods/; mv $r/mods/fw.bin $r/lib/firmware/mediatek/BT_RAM_CODE_MT7961_1_2_hdr.bin; cp bin/bluetoothd-* $r/opt/; cp bin/libasan.so.8 $r/usr/lib64/; cp guest-init guest.sh $r/; truncate -s 1800M root.img; mkfs.ext4 -q -d $r root.img; podman umount btcrash >/dev/null'
podman rm btcrash >/dev/null; ls -lhs root.img
