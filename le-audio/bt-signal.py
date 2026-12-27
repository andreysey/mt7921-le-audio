#!/usr/bin/env python3
"""Print the headphones' Bluetooth signal (dBm) and number of open links. Read-only."""
import fcntl, os, re, socket, struct, sys, time
HCIGETCONNLIST = 0x800448D4
def conns(s, dev=0, n=10):
    b = bytearray(struct.pack("HH", dev, n) + bytes(16 * n)); fcntl.ioctl(s, HCIGETCONNLIST, b, True)
    cnt = struct.unpack_from("H", b, 2)[0]
    return [struct.unpack_from("<H6sBBHI", b, 4 + 16 * i) for i in range(cnt)]
def rssi(s, h):
    s.setsockopt(socket.SOL_HCI, socket.HCI_FILTER, struct.pack("<IIIHxx", 1 << 4, 1 << 0xE, 0, 0))
    s.send(struct.pack("<BHBH", 1, (5 << 10) | 5, 2, h)); end = time.time() + 1
    while time.time() < end:
        p = s.recv(260)
        if p[1] == 0xE and struct.unpack_from("<H", p, 4)[0] == 0x1405: return struct.unpack_from("b", p, 9)[0] if p[6] == 0 else None
s = socket.socket(socket.AF_BLUETOOTH, socket.SOCK_RAW, socket.BTPROTO_HCI); DEV = int(sorted(x for x in os.listdir("/sys/class/bluetooth") if re.fullmatch(r"hci\d+", x))[0][3:]); s.bind((DEV,)); s.settimeout(1)
c = conns(s, DEV); acl = [x for x in c if x[2] in (1, 0x80)]
print(f"links {len(c)} types {[hex(x[2]) for x in c]} signal", [rssi(s, x[0]) for x in acl], "dBm")
