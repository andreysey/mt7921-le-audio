# LE Audio on a MediaTek MT7921 (Bazzite / Fedora)

Scripts, test results and an experimental kernel patch for LE Audio with a MediaTek
MT7921 combo card (Bluetooth USB `13d3:3563`, Wi-Fi PCIe `14c3:7961`) and a JBL Tune 670NC.
State: 2026-12-27.

Most of this was written with Claude, an AI assistant. The scripts are made for one laptop
and one headset. Read them before you run them.

## What works

- Music over LE Audio (`bap-sink`, LC3, 48 kHz), with Bluetooth firmware `20261207091133`.
- Automatic connection at login, about one minute after signing in.
- Wi-Fi at full speed, if it uses 5 GHz.

## Known problems

| Problem | State |
|---|---|
| The controller crashes when the sound links (CIS) are closed | Firmware fault. RFC patch below avoids the crash |
| 2.4 GHz Wi-Fi almost stops during LE Audio | Not solved. Use 5 GHz with a fixed BSSID |
| Switching to the headset microphone often fails | Not solved |
| `bluetoothd` 5.87 crashed twice | `reports/bluetoothd-crashes.txt`. One looks like bluez issue 2537 |
| Kernel BUG in `hci_unregister_dev()` after repeated controller crashes | Seen once, in the mail below |

## Patch results (real controller in a virtual machine)

| Kernel | Driver | Rounds | Missing confirmations | Crashes |
|---|---|---|---|---|
| 7.3.9 | original | 75 | 28 | 28 |
| 7.3.9 | patched | 80 | 30 | 0 |
| 7.4 | original | 16 | 6 | 6 |
| 7.4 | patched | 20 | 5 | 0 |

An earlier run with the original driver had 0 crashes in 40 rounds. The headset was briefly
connected to a phone early in the 7.3.9 test; the result is the same without that crash.
`result-patched-*` are from the first version of the patch (2 s wait), not this one.

## Folders

- `le-audio/`: scripts for daily use and for tests. `headphones.sh le` connects over LE Audio,
  `headphones.sh classic` goes back, `le-audio-check.sh` shows the state, `le-audio-off.sh`
  undoes the Bluetooth settings (not the autostart entry and not the firmware service:
  `firmware-always.sh --remove`).
- `bt-patch/rfc-0001-cis-disconnect.patch`: the kernel patch, for 7.3.9 and 7.4. GPL-2.0, like the kernel.
- `bt-patch/vm/`, `inject.py`: tests with an emulated controller.
- `bt-patch/real/`, `bt-patch/k74/`: test with the real controller, for 7.3.9 and 7.4.
  `bluetooth-back.sh` gives Bluetooth back if a test did not.
- `bt-patch/results/`: results and kernel logs.
- `reports/`: what was sent, and where.
- `NOTES.md`: how to build the test setup again, and what we learned.

The scripts expect `~/le-audio` and `~/bt-patch`. Kernel sources, built modules, disk images
and the firmware file are not included and have to be downloaded or built again.

## Reports

- Mail to linux-bluetooth, linux-wireless and linux-mediatek, 2026-12-27, subject
  "[RESEND] MT7921: LE Audio CIS stalls 2.4 GHz Wi-Fi, and missing CIS Disconnect Complete, then coredump (with RFC patch)"
- PipeWire: https://gitlab.freedesktop.org/pipewire/pipewire/-/work_items/5282#note_3879359

## Next steps

- [ ] Read replies. If there are none by about 10 January 2027, send a short reminder.
- [ ] If the developers like the patch: add a Signed-off-by and send it as a normal patch.
- [ ] Remove the firmware override when the system ships `20261207091133` or newer.
- [ ] Test the microphone again after a BlueZ update (`mic-volume-test.sh`).
- [ ] Maybe comment on https://github.com/bluez/bluez/issues/2537.

## Never add

Voice recordings, `btmon` recordings (`*.btsnoop`), coredumps and key copies. They can contain
Bluetooth keys or private data.
