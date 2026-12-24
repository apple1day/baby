#!/usr/bin/env python3
"""Print an available non-Air iPhone UDID; optionally pin BABY_SIMULATOR_OS."""
import json
import os
import re
import subprocess
import sys

result = subprocess.run(["xcrun", "simctl", "list", "devices", "available", "--json"],
                        check=True, capture_output=True, text=True)
devices = json.loads(result.stdout)["devices"]
requested_os = os.environ.get("BABY_SIMULATOR_OS", "").strip()
if requested_os and not re.fullmatch(r"\d+(?:\.\d+){0,2}", requested_os):
    print("BABY_SIMULATOR_OS must be an iOS version such as 26.2.", file=sys.stderr)
    raise SystemExit(1)
requested_version = tuple(int(part) for part in requested_os.split(".")) if requested_os else ()
preferred_models = {"iPhone 17": 3, "iPhone 17 Pro": 2, "iPhone 17 Pro Max": 1}
candidates = []
for runtime, entries in devices.items():
    if ".iOS-" not in runtime:
        continue
    version = tuple(int(x) for x in re.findall(r"\d+", runtime.split(".iOS-")[-1]))
    if requested_version and version[:len(requested_version)] != requested_version:
        continue
    for device in entries:
        name = device["name"]
        if device.get("isAvailable", True) and name.startswith("iPhone") and "Air" not in name:
            candidates.append((version, preferred_models.get(name, 0), name, device["udid"]))
if not candidates:
    scope = f" for iOS {requested_os}" if requested_os else ""
    print(f"No available non-Air iPhone simulator{scope}. Install the requested iOS runtime in Xcode > Settings > Components.", file=sys.stderr)
    raise SystemExit(1)
version, _, name, udid = sorted(candidates, reverse=True)[0]
print(f"Selected {name} on iOS {'.'.join(str(part) for part in version)}.", file=sys.stderr)
print(udid)

