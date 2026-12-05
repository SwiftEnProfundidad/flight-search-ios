#!/usr/bin/env python3
import json
import os
from pathlib import Path
import re
import subprocess

ROOT = Path(__file__).resolve().parents[1]
PROJECT = ["xcodebuild", "-project", str(ROOT / "FlightSearch.xcodeproj"), "-scheme", "FlightSearch"]


def choose(inventory, eligible, minimum):
    candidates = []
    for runtime, devices in inventory["devices"].items():
        version = re.fullmatch(r".*\.iOS-(\d+(?:-\d+)*)", runtime)
        if not version:
            continue
        release = tuple(map(int, version[1].split("-")))
        if release + (0,) * max(0, len(minimum) - len(release)) < minimum:
            continue
        for device in devices:
            is_phone = device.get("deviceTypeIdentifier", "").startswith("com.apple.CoreSimulator.SimDeviceType.iPhone-")
            if is_phone and device["isAvailable"] and device["udid"] in eligible:
                candidates.append((device["state"] == "Booted", release, device["udid"]))
    if not candidates:
        raise SystemExit("Install an iPhone simulator compatible with the FlightSearch scheme")
    return max(candidates)[2]


def selected_device():
    listing = subprocess.check_output([*PROJECT, "-showdestinations"], text=True)
    available = listing.partition("Ineligible destinations")[0]
    eligible = set(re.findall(r"platform:iOS Simulator,[^\n}]*?\bid:([0-9A-Fa-f-]{36})\b", available))
    override = os.environ.get("FLIGHT_SIMULATOR_ID")
    if override:
        if override not in eligible:
            raise SystemExit(f"Simulator {override} is not a FlightSearch destination")
        return override
    settings = json.loads(subprocess.check_output([*PROJECT, "-destination", "generic/platform=iOS Simulator",
                                                   "-showBuildSettings", "-json"]))
    app = next(item["buildSettings"] for item in settings if item["target"] == "FlightSearch")
    minimum = tuple(map(int, app["IPHONEOS_DEPLOYMENT_TARGET"].split(".")))
    inventory = json.loads(subprocess.check_output(["xcrun", "simctl", "list", "devices", "available", "--json"]))
    return choose(inventory, eligible, minimum)


if __name__ == "__main__":
    print(selected_device())
