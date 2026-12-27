# bap: use-after-free of the local PAC after two endpoint re-registrations (5.88 and master, reproducible, same crash as #2537)

AI disclosure: I did these tests with Claude (Anthropic's AI assistant, via Claude Code). It wrote the test scripts, read the logs and the code, and drafted this report.

### Description

bluetoothd crashes when WirePlumber is restarted twice while an LE Audio headset is connected. This looks like the crash from #2537, which was closed as stale. I can reproduce it with 5.88 and with master (fc302ab6774c), both built with AddressSanitizer:

| Action | 5.88 | master |
|---|---|---|
| Two WirePlumber restarts, a few seconds apart | 3 crashes in 3 tries | 1 crash in 1 try |
| One restart, then reconnect | 0 in 3 | 0 in 1 |
| Switch to `bap-duplex` and back | 0 in 2 | not tested |

The master run was cut short because the laptop went to sleep.

All four crashes are the same (5.88 shown, library and main loop frames removed):
```
heap-use-after-free src/shared/bap.c:1192 in bap_stream_clear_cfm

READ:
    #0 bap_stream_clear_cfm src/shared/bap.c:1192
    #1 bap_ucast_stream_new src/shared/bap.c:6968
    #2 bt_bap_stream_new src/shared/bap.c:6991
    #3 setup_config profiles/audio/bap.c:1939
    #4 bap_config_setup profiles/audio/bap.c:2004
    #5 queue_foreach src/shared/queue.c:207
    #6 bap_config profiles/audio/bap.c:2015
    #7 queue_foreach src/shared/queue.c:207
    #8 bap_select_complete profiles/audio/bap.c:2041
    #9 select_cb profiles/audio/bap.c:2067
    #10 pac_select_cb profiles/audio/media.c:1028
    #11 endpoint_reply profiles/audio/media.c:496

freed by:
    #1 bap_pac_free src/shared/bap.c:4372
    #2 bt_bap_remove_pac src/shared/bap.c:4869
    #3 media_endpoint_destroy profiles/audio/media.c:237
    #4 media_endpoint_remove profiles/audio/media.c:335
    #5 proxy_removed_cb profiles/audio/media.c:3539
    #6 proxy_free gdbus/client.c:608
    #9 service_disconnect gdbus/client.c:1415
    #20 main src/main.c:1745
```

### Likely cause (from reading the code, no fix tested)

1. First restart: `bt_bap_remove_pac()` calls `remove_lpac_streams()`. It takes the stream out of `bap->streams` and sets `stream->lpac = NULL`, but the stream stays in `ep->stream`.
2. The new endpoint is configured. `bap_ucast_stream_new()` finds `ep->stream`, reuses it and sets `stream->lpac` to the new PAC. It does not put the stream back into `bap->streams`.
3. Second restart: `remove_lpac_streams()` only searches `bap->streams`, so it misses this stream. The PAC is freed and `stream->lpac` still points to it.
4. The next configuration reuses the stream again, and `bap_stream_clear_cfm()` reads the freed PAC.

The bluetoothd debug log fits this: the stream is detached after the first restart, but not after the second.

### A second use-after-free

After the third crash, bluetoothd 5.88 was started again and hit a different one while the headset was reconnecting (seen once):
```
heap-use-after-free profiles/audio/bap.c:2479 in find_cig_enumerate_setup

READ:
    #0 find_cig_enumerate_setup profiles/audio/bap.c:2479
    #1 queue_find src/shared/queue.c:230
    #2 find_cig_ep profiles/audio/bap.c:2491
    #3 queue_find src/shared/queue.c:230
    #4 find_cig_session profiles/audio/bap.c:2504
    #5 queue_find src/shared/queue.c:230
    #6 find_cig_enumerate profiles/audio/bap.c:2539
    #7 bap_update_cigs_cb profiles/audio/bap.c:2693
    #14 main src/main.c:1745

freed by:
    #1 bap_stream_free src/shared/bap.c:1259
    #2 bt_bap_stream_unref src/shared/bap.c:1495
    #3 bap_ucast_detach src/shared/bap.c:1519
    #4 bap_stream_state_changed src/shared/bap.c:1654
    #5 bap_ep_set_status src/shared/bap.c:5747
    #6 read_ase_status src/shared/bap.c:5766
    #7 read_long_cb src/shared/gatt-client.c:3104
    #8 handle_rsp src/shared/att.c:913
    #9 can_read_data src/shared/att.c:1106
    #10 watch_callback src/shared/io-glib.c:173
    #16 main src/main.c:1745
```
Here `setup->stream` still points to a stream that was freed in `bap_ucast_detach()`. I have not looked into why.

### To reproduce

1. Connect an LE Audio headset and select the `bap-sink` profile.
2. `systemctl --user restart wireplumber; sleep 3; systemctl --user restart wireplumber`

In my tests the first restart was a stop and start of the `wireplumber` process, and the second followed about 4 seconds later.

### Crashes in daily use

With 5.87 (package `terra-bluez-5.87+1.git8750129efca8-2.fc45`) I had two crashes on the laptop itself:

- `setup_free` <- `bap_config_setup` <- `bap_config` <- `bap_select_complete` <- `pac_select_cb`, after a failed switch between `bap-sink` and `bap-duplex`, without a WirePlumber restart just before it. It may be a different bug, similar to #2300.
- `bap_ucast_detach` <- `notify_cb` <- `can_read_data`, 10 seconds after the second of two WirePlumber restarts. It crashed while reading `stream->lpac->ops`, so it is probably the bug described above.

### Setup

Tests: Fedora 45 virtual machine with the real controller passed through (MediaTek MT7921, USB 13d3:3563), kernel 7.3.9 with an experimental patch for a controller problem in `hci_sync.c`, PipeWire 1.6.12, WirePlumber 0.5.19. Headset: JBL Tune 670NC.

I can provide the full AddressSanitizer output and test a patch. The btmon trace may contain keys, so I am not attaching it.
