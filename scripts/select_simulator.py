#!/usr/bin/env python3
"""Print an available iPhone simulator UDID, preferring the newest iOS runtime."""
import json
import re
import subprocess
import sys

result = subprocess.run(["xcrun", "simctl", "list", "devices", "available", "--json"],
                        check=True, capture_output=True, text=True)
devices = json.loads(result.stdout)["devices"]
candidates = []
for runtime, entries in devices.items():
    if ".iOS-" not in runtime:
        continue
    version = tuple(int(x) for x in re.findall(r"\d+", runtime.split(".iOS-")[-1]))
    for device in entries:
        if device.get("isAvailable", True) and device["name"].startswith("iPhone"):
            candidates.append((version, device["name"], device["udid"]))
if not candidates:
    print("No available iPhone simulator. Install an iOS runtime in Xcode > Settings > Components.", file=sys.stderr)
    raise SystemExit(1)
print(sorted(candidates, reverse=True)[0][2])

