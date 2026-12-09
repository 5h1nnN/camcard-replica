#!/usr/bin/env python3
"""Opt in to real system tests only after verifying the dedicated simulator."""
import json
import plistlib
import subprocess
import sys
from pathlib import Path

derived, device, output = sys.argv[1:]
devices = json.loads(subprocess.check_output(["xcrun", "simctl", "list", "devices", "available", "-j"]))["devices"]
flat = [d for rows in devices.values() for d in rows]
chosen = next(d for d in flat if d["udid"] == device)
assert chosen["name"] == "Cardly-R5-Validation" and chosen["state"] == "Booted", "Use the dedicated booted R5 simulator"
assert all(d["state"] != "Booted" or d["udid"] == device for d in flat), "Only one simulator may be booted"
plans = sorted(Path(derived).glob("Build/Products/CamCardReplica_*.xctestrun"), key=lambda p: p.stat().st_mtime)
assert plans, "Run xcodebuild build-for-testing first"
plan = plistlib.loads(plans[-1].read_bytes())
def resolve_root(value):
    if isinstance(value, str): return value.replace("__TESTROOT__", str(plans[-1].parent))
    if isinstance(value, list): return [resolve_root(item) for item in value]
    if isinstance(value, dict): return {key: resolve_root(item) for key, item in value.items()}
    return value
plan = resolve_root(plan)
for configuration in plan["TestConfigurations"]:
    for target in configuration["TestTargets"]:
        target.setdefault("EnvironmentVariables", {})["R5_ENABLE_SYSTEM_INTEGRATION"] = "1"
        target.setdefault("TestingEnvironmentVariables", {})["R5_ENABLE_SYSTEM_INTEGRATION"] = "1"
Path(output).write_bytes(plistlib.dumps(plan))
print(output)
