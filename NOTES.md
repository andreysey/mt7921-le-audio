# Notes for continuing later

## Build the test setup again

Everything lives in `~/bt-patch` and `~/le-audio` (copy both folders there first).

**Firmware** (needed by `make-image.sh` and `firmware-always.sh`)
```
mkdir -p ~/le-audio/firmware-20261207 && cd ~/le-audio/firmware-20261207
curl -fLO https://gitlab.com/kernel-firmware/linux-firmware/-/raw/5935e54fe098/mediatek/BT_RAM_CODE_MT7961_1_2_hdr.bin
sha256sum BT_RAM_CODE_MT7961_1_2_hdr.bin   # 9005c275a688648a0f25f31a0922b0e90caeeb920b7647a1dfc89877273a1e9e
```

**Wi-Fi firmware** (optional, needed by `firmware-wifi.sh`, which also checks the checksums)
```
mkdir -p ~/le-audio/firmware-wifi-new && cd ~/le-audio/firmware-wifi-new
for f in WIFI_RAM_CODE_MT7961_1.bin WIFI_MT7961_patch_mcu_1_2_hdr.bin; do
  curl -fLO https://gitlab.com/kernel-firmware/linux-firmware/-/raw/fa7d56fb81f7/mediatek/$f
done
```

**Kernel 7.3.9** (the running kernel, with its `kernel-devel` package installed)
```
cd ~/bt-patch
git clone --depth 1 -b v7.3.9 https://github.com/gregkh/linux.git linux
cp -r linux/net/bluetooth build-orig; cp -r build-orig build-fix
git -C build-fix apply -p3 "$PWD/rfc-0001-cis-disconnect.patch"
for d in build-orig build-fix; do make -s -j6 -C /usr/src/kernels/$(uname -r) M=$PWD/$d modules; done
cd real && podman build -t localhost/bt-real . && ./make-image.sh
NOUSB=1 ./real-test.sh patched 1     # starts the VM without the chip
./real-test.sh both                  # long comparison with the chip
```
For another kernel version, use the matching source tag. The modules must match the running kernel.

**Kernel 7.4**: Fedora packages kernel-core, -modules-core, -modules and -devel 7.4.0-59.fc46 (koji),
unpacked to `k74/root`. Module sources from tag v7.4 in `k74/orig` and `k74/patched`. Build the
container `localhost/bt-build74` from `k74/Containerfile`, then run `k74/build.sh` and
`k74/real/make-image.sh`.

**Emulated controller**: build `localhost/bt-tester` from `vm/Containerfile`. `inject.py` adds
switches that lose or delay events. It expects copies of `net/bluetooth` named `t0` (original),
`t1` (first patch version, not included here) and `t2` (this patch).

**BlueZ crash test**: needs `real/mods` (made by `real/make-image.sh`) and the containers `bt-tester`
and `bt-real`. In `bluez-crash`: `podman build -t localhost/bluez-asan -f Containerfile.build .`,
then `./make-image.sh` and `./crash-test.sh both`. After the run on 2026-12-27 the scripts got
timeouts and a sleep lock. These changes were only checked without the chip.

All tests with the real chip also need a container `localhost/qemu-vm` with `qemu-system-x86_64`.

## What the patch does

The kernel waits 2 s for a CIS Disconnect Complete. The patch waits 5 s, then disconnects the ACL,
and resets the controller if that is not confirmed either. 2 s was too short: one confirmation
arrived after 2.7 s without a problem. After an ACL disconnect the headset has to reconnect.
In 5 of 100 patched rounds the links were not closed within the 7 s the test waits (0 of 91 with
the original driver).

## Learned along the way

- The controller loads new firmware only after a full shutdown, not after a restart.
- Secure Boot blocks self-built modules. That is why the tests run in a virtual machine.
- After a refused LE Remove CIG the controller can get stuck: it scans but does not connect.
  `bluetoothctl power off`, then `power on` fixes it. `headphones.sh` does this by itself.
- After a crash the adapter can be called `hci1` instead of `hci0`.
- After a WirePlumber restart, run `headphones.sh le` again. Avoid several restarts in a row.
- 2.4 GHz Wi-Fi stays slow with 2, 5 or 13 retransmissions. Signal strength does not explain it.
- Wi-Fi firmware `20261207090846a` does not help on 2.4 GHz either (tested 2026-12-29).
- 5 GHz Wi-Fi drops during background scans. A fixed BSSID in the Wi-Fi profile stops them.
- On the laptop: 17 open/close rounds, 1 crash (`reports/laptop-crash-test.txt`).
- `bluetoothd` crashes: same functions unchanged in BlueZ 5.88 and in master on 2026-12-27.
- `lend.sh` masks `bluetooth.service` until the next start or the end of the test. Without that, the
  desktop started it again about twice a second. If a test is cut off, run `bluetooth-back.sh`.
- The kernel mailing lists reject HTML mail. Use plain text mode.
