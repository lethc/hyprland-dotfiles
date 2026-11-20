#!/usr/bin/env python3
"""Save and explicitly restore Hyprland display and workspace arrangements."""

import argparse
import fcntl
import json
from pathlib import Path
import re
import subprocess
import tempfile
import time

from hypr_settings import hyprctl


class ProfileError(Exception):
    pass


def hypr_json(*args):
    records = hyprctl(*args)
    if not isinstance(records, list):
        raise ProfileError("unavailable")
    return records


def hypr_eval(script):
    result = subprocess.run(["hyprctl", "eval", script], capture_output=True, text=True, timeout=3)
    if result.returncode or result.stdout.strip() != "ok":
        raise ProfileError("compositor")


def display_layout(monitor):
    return {
        "name": monitor["name"],
        "description": monitor["description"],
        "serial": monitor.get("serial", ""),
        "mode": f'{monitor["width"]}x{monitor["height"]}',
        "rate": round(monitor["refreshRate"], 3),
        "x": monitor["x"],
        "y": monitor["y"],
        "scale": monitor["scale"],
        "transform": monitor["transform"],
        "mirror": monitor.get("mirrorOf", "none"),
    }


def active_displays():
    return {m["name"]: m for m in hypr_json("monitors") if not m.get("disabled")}


def existing_workspaces(displays):
    assignments = {}
    for workspace in hypr_json("workspaces"):
        name = workspace["name"]
        if (workspace.get("type") == "special" or name.startswith("special:")
                or workspace["monitor"] not in displays):
            continue
        # The IPC address keeps the original identity when a workspace is renamed.
        selector = workspace.get("address")
        if not selector:
            wid = workspace.get("id")
            selector = str(wid) if type(wid) is int and wid > 0 else "name:" + name
        assignments[selector] = workspace["monitor"]
    return assignments


def same_display(saved, live):
    return live is not None and all(live.get(key, "") == saved[key] for key in ("description", "serial"))


def matches_topology(displays, live):
    return bool(displays) and displays.keys() == live.keys() and all(
        same_display(display, live[name]) for name, display in displays.items()
    )


def same_geometry(display, monitor):
    actual = display_layout(monitor)
    return all(actual[key] == display[key] for key in ("mode", "x", "y", "transform", "mirror")) and (
        abs(actual["rate"] - display["rate"]) < 0.06
        and abs(actual["scale"] - display["scale"]) < 0.001
    )


def valid_display(display):
    return (
        re.fullmatch(r"[A-Za-z0-9_.-]+", display["name"])
        and re.fullmatch(r"[1-9]\d*x[1-9]\d*", display["mode"])
        and type(display["rate"]) in (int, float) and 0 < display["rate"] < 1000
        and type(display["scale"]) in (int, float) and 0.5 <= display["scale"] <= 3
        and type(display["transform"]) is int and 0 <= display["transform"] <= 7
        and type(display["x"]) is int and type(display["y"]) is int
        and display["mirror"] == "none"
    )


def mode_offered(display, monitor):
    for mode in monitor.get("availableModes", []):
        match = re.fullmatch(r"(\d+x\d+)@([\d.]+)Hz", mode)
        if match and display["mode"] == match[1] and abs(display["rate"] - float(match[2])) < 0.06:
            return True
    return False


def set_displays(displays, live):
    rules = []
    for name, display in displays.items():
        if not same_display(display, live.get(name)) or same_geometry(display, live[name]):
            continue
        rules.append(
            'hl.monitor({output = "%s", mode = "%s@%s", position = "%sx%s", scale = %s, transform = %s})'
            % (name, display["mode"], display["rate"], display["x"], display["y"], display["scale"], display["transform"])
        )
    if rules:
        hypr_eval("\n".join(rules))


def lua_quote(value):
    # Byte escapes work for UTF-8 names, including quotes, spaces and backslashes.
    return '"' + "".join(f"\\{byte:03d}" for byte in value.encode("utf-8")) + '"'


def set_workspaces(assignments, live, destinations):
    current = existing_workspaces(live)
    pending = {selector: output for selector, output in assignments.items()
               if selector in current and current[selector] != output and output in destinations}
    if not pending:
        return

    moves = []
    for selector, output in pending.items():
        workspace, monitor = lua_quote(selector), lua_quote(output)
        moves.append(
            f"if hl.get_workspace({workspace}) and hl.get_monitor({monitor}) then "
            f"hl.dispatch(hl.dsp.workspace.move({{workspace = {workspace}, monitor = {monitor}}})) end"
        )
    hypr_eval("\n".join(moves))
    current = existing_workspaces(live)
    if any(selector in current and current[selector] != output for selector, output in pending.items()):
        raise ProfileError("compositor")


def verify_displays(displays, *, exact=True):
    # Hyprland applies monitor rules after the eval returns.
    for _ in range(12):
        live = active_displays()
        if ((exact and not matches_topology(displays, live))
                or any(not same_display(display, live.get(name))
                       for name, display in displays.items())):
            raise ProfileError("topology")
        if all(same_geometry(display, live[name]) for name, display in displays.items()):
            return live
        time.sleep(0.12)
    raise ProfileError("compositor")


def restore_profile(profile, live):
    displays = {display["name"]: display for display in profile["displays"]}
    if not matches_topology(displays, live):
        raise ProfileError("topology")
    previous = {name: display_layout(monitor) for name, monitor in live.items()}
    if not all(map(valid_display, previous.values())) or not all(map(valid_display, displays.values())):
        raise ProfileError("unsupported")
    if not all(same_geometry(display, live[name]) or mode_offered(display, live[name])
               for name, display in displays.items()):
        raise ProfileError("unsupported")

    assignments = profile["workspaces"]
    original_workspaces = existing_workspaces(live)
    try:
        set_displays(displays, live)
        live = verify_displays(displays)
        set_workspaces(assignments, live, live)
    except (OSError, subprocess.SubprocessError, ValueError, ProfileError) as error:
        try:
            live = active_displays()
            connected = {name: display for name, display in previous.items()
                         if same_display(display, live.get(name))}
            set_displays(connected, live)
            live = verify_displays(connected, exact=False)
            set_workspaces(original_workspaces, live, connected)
        except (OSError, subprocess.SubprocessError, ValueError, ProfileError):
            raise ProfileError("rollback") from error
        raise ProfileError("apply-failed") from error


def read_state(path):
    try:
        data = json.loads(path.read_text())
        if data.get("version") != 1 or not isinstance(data.get("profiles"), dict):
            raise ValueError
        for profile in data["profiles"].values():
            displays = profile["displays"]
            if (not isinstance(displays, list) or not displays
                    or len({display["name"] for display in displays}) != len(displays)
                    or not all(map(valid_display, displays))
                    or not all(isinstance(display[key], str) for display in displays
                               for key in ("description", "serial"))
                    or not isinstance(profile["workspaces"], dict)
                    or any(output not in {display["name"] for display in displays}
                           for output in profile["workspaces"].values())):
                raise ValueError
        return data["profiles"]
    except FileNotFoundError:
        return {}
    except (AttributeError, KeyError, ValueError, TypeError) as error:
        raise ProfileError("storage") from error


def write_state(path, profiles):
    with tempfile.NamedTemporaryFile(mode="w", dir=path.parent, encoding="utf-8", delete=False) as out:
        temporary = Path(out.name)
        try:
            json.dump({"version": 1, "profiles": profiles}, out, ensure_ascii=False, indent=2, allow_nan=False)
            out.write("\n")
            out.close()
            temporary.replace(path)
        finally:
            temporary.unlink(missing_ok=True)


def run(path, action, name):
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.with_suffix(".lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        profiles = read_state(path)
        live = active_displays()
        if action == "save":
            if not name or len(name) > 48 or not name.isprintable():
                raise ProfileError("name")
            if any(existing.casefold() == name.casefold() for existing in profiles):
                raise ProfileError("duplicate")
            displays = [display_layout(monitor) for monitor in live.values()]
            if not displays or not all(map(valid_display, displays)):
                raise ProfileError("unsupported")
            profiles[name] = {"displays": displays, "workspaces": existing_workspaces(live)}
            write_state(path, profiles)
        elif action == "apply":
            if name not in profiles:
                raise ProfileError("missing")
            restore_profile(profiles[name], live)
        elif action == "delete":
            if name not in profiles:
                raise ProfileError("missing")
            del profiles[name]
            write_state(path, profiles)
        return {
            "status": action,
            "connected": list(live),
            "profiles": [{
                "name": name,
                "outputs": [display["name"] for display in profile["displays"]],
                "compatible": matches_topology({display["name"]: display for display in profile["displays"]}, live),
            } for name, profile in sorted(profiles.items(), key=lambda item: item[0].casefold())],
        }


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("state", type=Path)
    parser.add_argument("action", choices=("list", "save", "apply", "delete"))
    parser.add_argument("name", nargs="?", default="")
    args = parser.parse_args()
    try:
        result = run(args.state, args.action, args.name.strip())
    except ProfileError as error:
        result = {"error": str(error)}
    except (OSError, subprocess.SubprocessError, ValueError, TypeError, KeyError):
        result = {"error": "unavailable"}
    print(json.dumps(result))


if __name__ == "__main__":
    main()
