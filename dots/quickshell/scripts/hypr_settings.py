#!/usr/bin/env python3
"""Print Hyprland's current values for the Settings window as one JSON line.

{"options": {key: value}, "monitors": [...]} — options missing from this
Hyprland build are left out, so the window hides their rows.
"""
import json
import subprocess
import sys
from pathlib import Path

SCHEMA = Path(__file__).resolve().parents[1] / "config" / "hypr-options.json"


def hyprctl(*args):
    result = subprocess.run(["hyprctl", "-j", *args], capture_output=True, text=True, timeout=5)
    return json.loads(result.stdout) if result.returncode == 0 else None


def convert(option, raw):
    kind = option["type"]
    if "bool" in raw:
        value = raw["bool"]
    elif "int" in raw:
        value = raw["int"]
    elif "float" in raw:
        value = round(raw["float"], 4)
    elif "css" in raw:
        value = int(float(raw["css"].split()[0]))
    elif "str" in raw:
        value = "" if raw["str"] == "[[EMPTY]]" else raw["str"]
    else:
        return None
    if kind == "bool":
        return bool(value)
    if kind == "int":
        return int(value)
    if kind == "float":
        return float(value)
    if kind == "choice":
        values = [choice["value"] for choice in option["options"]]
        if value in values:
            return value
        if value == "":
            # Unset: libinput uses the option's default (adaptive acceleration).
            return option["default"]
        if isinstance(values[0], int) and isinstance(value, (int, float)):
            return int(value)
        return value
    return None


def main():
    schema = json.loads(SCHEMA.read_text())
    options = {}
    for option in schema["options"]:
        try:
            raw = hyprctl("getoption", option["key"].replace(".", ":"))
        except (subprocess.SubprocessError, json.JSONDecodeError):
            raw = None
        if isinstance(raw, dict):
            value = convert(option, raw)
            if value is not None:
                options[option["key"]] = value
    monitors = []
    for monitor in hyprctl("monitors", "all") or []:
        monitors.append({
            "name": monitor["name"],
            "description": monitor.get("description", ""),
            "width": monitor["width"],
            "height": monitor["height"],
            "refreshRate": round(monitor["refreshRate"], 2),
            "x": monitor["x"],
            "y": monitor["y"],
            "scale": monitor["scale"],
            "transform": monitor["transform"],
            "disabled": monitor.get("disabled", False),
            "modes": list(dict.fromkeys(mode.replace("Hz", "") for mode in monitor.get("availableModes", []))),
        })
    print(json.dumps({"options": options, "monitors": monitors}))


if __name__ == "__main__":
    sys.exit(main())
