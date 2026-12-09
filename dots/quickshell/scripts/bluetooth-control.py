#!/usr/bin/env python3
"""Bluetooth status and audio repair for the Quickshell bar.

A headset can show "Connected: yes" while only its Bluetooth LE link is up. LE carries no sound, so
PipeWire has no audio card for it and everything plays on the speakers. This script looks at both
the Bluetooth link (BR/EDR vs LE) and the audio side (card, profile, default output) and tells the
bar what is wrong; `repair` reconnects the device and fixes the profile and the output.

Usage: bluetooth-control.py status
       bluetooth-control.py power on|off
       bluetooth-control.py connect|disconnect|repair AA:BB:CC:DD:EE:FF
Every command prints one JSON status object, with the outcome of the action under "result".
"""
import json
import re
import subprocess
import sys
import time

MAC = re.compile(r"^[0-9A-Fa-f]{2}(:[0-9A-Fa-f]{2}){5}$")
ANSI = re.compile(r"\x1b\[[0-9;]*[A-Za-z]|\x01|\x02")
AUDIO_UUIDS = ("0000110b", "0000110d")  # A2DP sink and advanced audio distribution
# Connected devices in these states are not producing sound where the user expects it.
PROBLEMS = {"no-audio", "profile-off", "not-default"}
FIXABLE = PROBLEMS | {"call-profile", "disconnected"}


def run(command, timeout=6):
    """(returncode, text) of a command; a missing tool or a timeout is a failure, not an exception."""
    try:
        result = subprocess.run(command, capture_output=True, text=True, timeout=timeout)
    except (OSError, subprocess.SubprocessError):
        return 127, ""
    return result.returncode, ANSI.sub("", result.stdout + result.stderr)


def fields(text):
    """`Key: value` lines of bluetoothctl show/info; UUIDs are collected apart."""
    values, uuids = {}, []
    for line in text.splitlines():
        key, separator, value = line.strip().partition(": ")
        if not separator:
            continue
        if key == "UUID":
            uuids.append(value.lower())
        else:
            values[key] = value
    values["_uuids"] = uuids
    return values


def yes(value):
    return None if value is None else value.strip().lower().startswith("yes")


def battery(value):
    match = re.search(r"\((\d+)\)", value or "")
    return int(match.group(1)) if match else None


def adapter():
    code, text = run(["bluetoothctl", "show"])
    info = fields(text)
    if code or "Powered" not in info:
        return None
    blocked = "Soft blocked: yes" in run(["rfkill", "list", "bluetooth"])[1]
    return {"powered": bool(yes(info["Powered"])), "blocked": blocked, "name": info.get("Name", "")}


def devices():
    code, text = run(["bluetoothctl", "devices", "Paired"])
    found = []
    for line in text.splitlines():
        parts = line.split(maxsplit=2)
        if len(parts) >= 2 and parts[0] == "Device" and MAC.match(parts[1]):
            found.append((parts[1].upper(), parts[2] if len(parts) > 2 else parts[1]))
    return found


def audio_objects():
    """Bluetooth audio cards and sinks from PipeWire, and the default output."""
    def listing(kind):
        code, text = run(["pactl", "-f", "json", "list", kind])
        try:
            return json.loads(text) if not code else []
        except ValueError:
            return []
    cards = {card["name"]: card for card in listing("cards") if str(card.get("name", "")).startswith("bluez_card.")}
    sinks = {sink["name"]: sink for sink in listing("sinks") if str(sink.get("name", "")).startswith("bluez_output.")}
    return cards, sinks, run(["pactl", "get-default-sink"])[1].strip()


def classify(device, card, sink, default_sink):
    """The state of a paired device: why its sound does or does not work."""
    if not device["connected"]:
        return "disconnected"
    if not device["audio"]:
        return "connected"
    if device["bredr"] is False or card is None:
        return "no-audio"  # only the LE link is up, or PipeWire has not created the card
    profile = card.get("active_profile", "")
    if profile == "off":
        return "profile-off"
    if sink is None:
        return "no-audio"
    if default_sink != sink["name"]:
        return "not-default"
    return "call-profile" if profile.startswith("headset") or "hfp" in profile or "hsp" in profile else "ready"


def describe(mac, name, cards, sinks, default_sink):
    info = fields(run(["bluetoothctl", "info", mac])[1])
    uuids = info["_uuids"]
    connected = bool(yes(info.get("Connected")))
    bredr = yes(info.get("BREDR.Connected"))
    key = mac.replace(":", "_")
    card = cards.get("bluez_card." + key)
    sink = next((value for value in sinks.values() if value["name"].startswith("bluez_output." + key)), None)
    device = {
        "mac": mac,
        "name": info.get("Alias") or name,
        "icon": info.get("Icon", ""),
        "connected": connected,
        "bredr": bredr,
        "le": yes(info.get("LE.Connected")),
        "audio": any(uuid.startswith(AUDIO_UUIDS) for uuid in uuids) or info.get("Icon", "").startswith("audio-"),
        "battery": battery(info.get("Battery Percentage")),
        "profile": (card or {}).get("active_profile", ""),
    }
    device["state"] = classify(device, card, sink, default_sink)
    device["canFix"] = device["state"] in FIXABLE and device["audio"]
    return device


def status():
    state = adapter()
    if state is None:
        return {"ok": True, "available": False, "powered": False, "blocked": False, "summary": "unavailable",
                "devices": [], "problems": 0}
    listed = []
    if state["powered"]:
        cards, sinks, default_sink = audio_objects()
        listed = [describe(mac, name, cards, sinks, default_sink) for mac, name in devices()]
    listed.sort(key=lambda device: (not device["connected"], device["name"].lower()))
    problems = sum(1 for device in listed if device["state"] in PROBLEMS)
    connected = any(device["connected"] for device in listed)
    summary = "off" if not state["powered"] else "problem" if problems else "connected" if connected else "idle"
    return {"ok": True, "available": True, **state, "summary": summary, "devices": listed, "problems": problems}


def find(mac):
    cards, sinks, default_sink = audio_objects()
    name = next((value for address, value in devices() if address == mac), mac)
    return describe(mac, name, cards, sinks, default_sink), cards, sinks


def set_power(on):
    if on:
        run(["rfkill", "unblock", "bluetooth"])
    code, text = run(["bluetoothctl", "power", "on" if on else "off"], 8)
    return {"ok": code == 0, "action": "power"}


def connect(mac):
    code, text = run(["bluetoothctl", "connect", mac], 25)
    return code == 0 and "Failed" not in text


def disconnect(mac):
    return run(["bluetoothctl", "disconnect", mac], 10)[0] == 0


def wait_for_card(mac, seconds, pause=0.5):
    """Wait until PipeWire has the audio card and sink of the device."""
    deadline = time.monotonic() + seconds
    while True:
        device, cards, sinks = find(mac)
        if device["state"] not in ("no-audio", "disconnected") or time.monotonic() >= deadline:
            return device
        time.sleep(pause)


def route_audio(device):
    """Use the music profile and make the device the default output, moving what is playing."""
    key = device["mac"].replace(":", "_")
    cards, sinks, default_sink = audio_objects()
    card = cards.get("bluez_card." + key)
    sink = next((value["name"] for value in sinks.values() if value["name"].startswith("bluez_output." + key)), None)
    if card and card.get("active_profile") != "a2dp-sink" and "a2dp-sink" in (card.get("profiles") or {}):
        run(["pactl", "set-card-profile", card["name"], "a2dp-sink"])
        time.sleep(0.8)
        sinks = audio_objects()[1]
        sink = next((value["name"] for value in sinks.values() if value["name"].startswith("bluez_output." + key)), sink)
    if sink and default_sink != sink:
        run(["pactl", "set-default-sink", sink])
        for line in run(["pactl", "list", "short", "sink-inputs"])[1].splitlines():
            stream = line.split("\t", 1)[0]
            if stream.isdigit():
                run(["pactl", "move-sink-input", stream, sink])


def repair(mac):
    """Reconnect the device when its audio link is missing, then fix the profile and the output."""
    steps = []
    state = adapter()
    if state is None:
        return {"ok": False, "reason": "unavailable", "steps": steps}
    if not state["powered"] or state["blocked"]:
        set_power(True)
        steps.append("power")
        time.sleep(1)
    device, cards, sinks = find(mac)
    if device["state"] in ("no-audio", "disconnected"):
        if device["connected"]:
            disconnect(mac)
            steps.append("disconnect")
            time.sleep(1.5)
        if not connect(mac):
            steps.append("connect-failed")
            return {"ok": False, "reason": "connect", "steps": steps, "state": "disconnected"}
        steps.append("connect")
        device = wait_for_card(mac, 10)
    if device["state"] in ("profile-off", "not-default", "call-profile", "ready"):
        route_audio(device)
        steps.append("route")
        device, cards, sinks = find(mac)
    return {"ok": device["state"] == "ready", "reason": device["state"], "steps": steps, "state": device["state"]}


def main(argv):
    command = argv[1] if len(argv) > 1 else "status"
    result = None
    if command == "power" and len(argv) == 3 and argv[2] in ("on", "off"):
        result = set_power(argv[2] == "on")
    elif command in ("connect", "disconnect", "repair") and len(argv) == 3 and MAC.match(argv[2]):
        mac = argv[2].upper()
        if command == "repair":
            result = repair(mac)
        else:
            result = {"ok": connect(mac) if command == "connect" else disconnect(mac), "action": command}
    elif command != "status":
        print(json.dumps({"ok": False, "error": "invalid command"}))
        return 2
    report = status()
    if result is not None:
        report["result"] = result
    print(json.dumps(report))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
