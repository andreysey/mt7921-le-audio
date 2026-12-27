**Test report: MediaTek MT7921 (`13d3:3563`) with JBL Tune 670NC, unicast works, with two controller problems**

AI disclosure: I did these tests with Claude (Anthropic's AI assistant, via Claude Code). It wrote the test scripts and the kernel patch mentioned below, read the logs and drafted this comment. The listening tests and the decision to post are mine.

**Setup.** ASUS Vivobook M3401QC, Bazzite (Fedora 45 based), kernel 7.3.9, BlueZ 5.87 (package `5.87+1.git8750129efca8`), PipeWire 1.6.12, WirePlumber 0.5.18, liblc3 1.1.3. `Experimental = true`, `KernelExperimental` with the ISO socket and LL privacy UUIDs, `ControllerMode` left at the default (dual). `PreferredBearer` set to `le` for the headset.

**Works with BT firmware 20261207091133**
- `bap-sink`: 48 kHz, 7.5 ms, 117 octets, RTN 13, 2 CIS. Clean stereo.
- `bap-duplex`: 32 kHz, 7.5 ms, 60 octets, RTN 2. Playback and microphone worked together for 2 minutes in one test. Speech was recorded at only about -50 dBFS. I did not note the source volume then (it was 100 % when I checked later), so I can't say if the headset is quiet. In two later tests the microphone did not work, see below.
- The headset reconnects over LE Audio after being switched off and on (tried once).
- Playback was stable. The controller sometimes crashes when the CIS are closed, see below.

**Controller crash when the CIS are closed**, seen with BT firmware 20260224111243 and 20261207091133:
```
Bluetooth: hci0: Opcode 0x2065 failed: -16
Bluetooth: hci0: Mediatek coredump end
Bluetooth: hci0: command tx timeout
usb 3-2: reset high-speed USB device number 3 using xhci_hcd
```
In a btmon recording, the controller accepted HCI Disconnect for both CIS but never sent Disconnect Complete. The kernel gave up after 2 seconds, LE Remove CIG was refused, and the coredump followed. The newer firmware (linux-firmware commit 5935e54fe098, first release tag 20261224) does not fix it.

How often this happens varies a lot. Opening and closing the CIS repeatedly gave 1 crash in 17 rounds on the laptop. In a virtual machine with the same controller passed through, one run had 0 crashes in 40 rounds, and later runs had 28 in 75 (kernel 7.3.9) and 6 in 16 (kernel 7.4). Kernel 7.4 does not fix it. It looks like a controller firmware problem, not a PipeWire one.

An experimental kernel patch, which waits longer and then disconnects the ACL, had 0 crashes in 100 rounds. The headset still has to reconnect when the event is missing. I sent the report and the patch to linux-bluetooth, linux-wireless and linux-mediatek on 2026-12-27 (subject "[RESEND] MT7921: LE Audio CIS stalls 2.4 GHz Wi-Fi, and missing CIS Disconnect Complete, then coredump").

Closing the CIS less often should make the crash rarer. I use `session.suspend-timeout-seconds = 0`, originally to avoid a few seconds of silence when playback starts. I have not measured its effect on the crash.

**Other observations**
- In dual mode the headset sometimes connects over BR/EDR and LE together, and A2DP is then selected. Disconnecting `org.bluez.Bearer.BREDR1` and selecting `bap-sink` fixes it.
- After a WirePlumber restart (also at login, if the headset connected at the login screen) the BAP profiles don't come back until LE is reconnected.
- Switching between `bap-sink` and `bap-duplex` takes 8 to 10 seconds and is not reliable. On the way to duplex, bluetoothd logs `setup_qos() Failed to Configure QoS`. Sometimes it recovers. In two later tests it did not: `Acquire` failed with `NoReply` both times. In the first one, `iso_connect_cb()` also logged `Connection timed out (110)`, and the source delivered only silence.
- bluetoothd 5.87 crashed twice (SIGSEGV), in two different places:
  - `setup_free` <- `bap_config_setup` <- `bap_config` <- `bap_select_complete` <- `pac_select_cb`, after such a failed profile switch and without a WirePlumber restart. This looks like https://github.com/bluez/bluez/issues/2537, which was closed as stale.
  - `bap_ucast_detach` <- `notify_cb` <- `can_read_data`, 10 seconds after the second of two WirePlumber restarts within 30 seconds.
- With the two-CIS combined sink, `mod.combine-stream: out of playback buffers` is logged about 46 times per second while the sink is idle but not suspended. With `session.suspend-timeout-seconds = 0` this never stops.

**Wi-Fi on the same card while the CIS links are open** (BT firmware 20261207091133, short measurements)

| Wi-Fi band | Headset audio | Download |
|---|---|---|
| 2.4 GHz | CIS open | 0 to 2 Mbit/s |
| 2.4 GHz | A2DP AAC playing | 29 Mbit/s |
| 2.4 GHz | CIS closed | 48 to 80 Mbit/s |
| 5 GHz | CIS open | about 140 Mbit/s, with dips |
| 5 GHz | CIS open, Wi-Fi background scans stopped | about 140 Mbit/s, no dips in 3 minutes |

- 2.4 GHz Wi-Fi is close to unusable while CIS are open. Lowering RTN from 13 to 5 or 2 (`bluez5.bap.rtn`) did not help.
- On 5 GHz, downloads dropped to 4 to 40 Mbit/s for 5 to 10 seconds during each Wi-Fi background scan (every 35 s here). Setting the BSSID in the NetworkManager profile stopped the scans and the dips.
- Some earlier 5 GHz measurements were also slow (1 to 21 Mbit/s). I did not record scans at that time, so I can't say why.

**Suggested wiki rows**

Controller:

| Device | ID | Updated on | Ucast | Bcast | Notes |
| ------ | ------ | ------- | ------- | ------- | ------- |
| Mediatek MT7921 | USB 13d3:3563 | 2026-12-27 | X | ? | Ucast works with BT firmware 20261207091133. Bcast not tested. 2.4 GHz Wi-Fi on the same card is close to unusable while CIS are open, 5 GHz works. Controller sometimes crashes when CIS are closed (firmware 20260224111243 and 20261207091133), reported to linux-bluetooth. |

Headset:

| Device | Updated on | TMAP | GMAP | Bad duplex | Notes |
| ------ | ------- | ------- | ------- | ------- | ------- |
| JBL Tune 670NC | 2026-12-27 | X | - | ? | Ucast works OK. Bcast not tested. Tested with "LE-Audio" switched on in the JBL app. Duplex worked once, but switching to it is not reliable. |

**Limits.** One laptop, one headset, one day. I can provide `btmon` or debug logs if that helps.
