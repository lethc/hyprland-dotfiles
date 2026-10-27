#!/usr/bin/env python3
"""Blue-light filter and gamma control for the Quickshell bar."""
import argparse
import fcntl
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import time

# Keep the preference shared with the user's existing Waybar controls.
STATE_FILE = Path.home() / ".cache/waybar/sunset-state"
CACHE = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache") / "quickshell"
TEMPERATURE = 3500


def preference():
    try:
        return STATE_FILE.read_text().strip() == "on"
    except FileNotFoundError:
        return False


def ipc(*args):
    result = subprocess.run(["hyprctl", "hyprsunset", *args], text=True,
                            capture_output=True, timeout=2)
    if result.returncode:
        raise RuntimeError((result.stderr or result.stdout).strip() or "hyprsunset no responde")
    return result.stdout.strip()


def current():
    temperature = int(float(ipc("temperature")))
    gamma = float(ipc("gamma"))
    if not 1000 <= temperature <= 20000 or not 0 <= gamma <= 200:
        raise RuntimeError("Estado de hyprsunset no válido")
    return temperature, gamma


def status():
    desired = preference()
    try:
        temperature, gamma = current()
        return {"ok": True, "available": True, "enabled": desired,
                "temperature": temperature, "gamma": gamma, "error": ""}
    except (RuntimeError, ValueError, OSError, subprocess.TimeoutExpired):
        return {"ok": True, "available": False, "enabled": False,
                "temperature": None, "gamma": None, "error": ""}


def ensure_running():
    try:
        current()
        return False
    except (RuntimeError, ValueError, OSError, subprocess.TimeoutExpired):
        pass
    started = subprocess.run(["pgrep", "-x", "hyprsunset"], capture_output=True).returncode != 0
    if started:
        subprocess.Popen(["hyprsunset", "--identity"], stdin=subprocess.DEVNULL,
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                         start_new_session=True)
    deadline = time.monotonic() + 4
    while time.monotonic() < deadline:
        try:
            current()
            return started
        except (RuntimeError, ValueError, OSError, subprocess.TimeoutExpired):
            time.sleep(0.1)
    raise RuntimeError("No se pudo conectar con hyprsunset")


def save_preference(enabled):
    STATE_FILE.parent.mkdir(parents=True, exist_ok=True)
    fd, temporary = tempfile.mkstemp(prefix=".sunset-state-", dir=STATE_FILE.parent)
    try:
        with os.fdopen(fd, "w") as stream:
            stream.write("on\n" if enabled else "off\n")
        os.replace(temporary, STATE_FILE)
    finally:
        if os.path.exists(temporary):
            os.unlink(temporary)


def control(action, percent=None):
    if action not in ("status", "toggle", "increase", "decrease", "brightness"):
        raise ValueError("Unknown hyprsunset action")
    if action == "brightness" and (not isinstance(percent, int) or isinstance(percent, bool) or not 10 <= percent <= 100):
        raise ValueError("Brightness must be between 10 and 100")
    if not shutil.which("hyprctl") or not shutil.which("hyprsunset"):
        raise RuntimeError("Falta hyprctl o hyprsunset")
    if action == "status":
        return status()
    CACHE.mkdir(parents=True, exist_ok=True)
    with (CACHE / "sunset.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        enabled = preference()
        started = ensure_running()
        if action == "toggle":
            enabled = not (enabled and not started)
            ipc("temperature", str(TEMPERATURE)) if enabled else ipc("identity")
            # Never advertise a new preference when the native command failed.
            save_preference(enabled)
        else:
            if started and enabled:
                ipc("temperature", str(TEMPERATURE))
            _, gamma = current()
            # Retain the current temperature; scrolling only adjusts brightness.
            value = percent if action == "brightness" else min(100, max(10, gamma + (10 if action == "increase" else -10)))
            ipc("gamma", f"{value:g}")
        return status()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("status", "toggle", "increase", "decrease", "brightness"), default="status", nargs="?")
    parser.add_argument("--percent", type=int, choices=range(10, 101), metavar="10..100")
    args = parser.parse_args()
    if (args.action == "brightness") != (args.percent is not None):
        parser.error("brightness requires --percent; other actions do not accept it")
    try:
        result = control(args.action, args.percent)
    except (RuntimeError, ValueError, OSError, subprocess.TimeoutExpired) as error:
        print(json.dumps({"ok": False, "error": str(error)}, ensure_ascii=False))
        return 1
    print(json.dumps(result, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
