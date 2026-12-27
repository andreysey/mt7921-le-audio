#!/usr/bin/env bash
# Only reads, changes nothing.
. "$(dirname "$(readlink -f "$0")")/common.sh"
echo "Settings:";  grep -E '^(ControllerMode|Experimental|KernelExperimental)' "$CONF" | sed 's/^/  /'
bluetoothctl show | grep -q 00001850 && echo "Laptop side: LE Audio is ON" || echo "Laptop side: LE Audio is OFF"
a=$(bluetoothctl devices Paired | grep -F "$NAME" | awk '{print $2}' | head -1)
if [ -z "$a" ]; then echo "Headphones: not paired"; else echo "Headphones:$(bluetoothctl info "$a" | grep -E '^\s*Connected' | head -1)"; fi
pw-dump | python3 -c '
import json,sys
for o in json.load(sys.stdin):
    i=o.get("info") or {}; p=i.get("props") or {}; q=i.get("params") or {}
    if p.get("device.api")=="bluez5" and "EnumProfile" in q:
        act=[x["name"] for x in q.get("Profile",[])]
        print("Sound profiles:")
        for x in q["EnumProfile"]: print("  ","->" if x["name"] in act else "  ",x.get("description"))
        print("RESULT:","LE Audio is in use" if any(n.startswith("bap") for n in act) else "LE Audio is NOT in use")'
