#!/usr/bin/env python3
"""Print the "About this computer" facts for the Settings window as JSON."""
import json
import os
import platform
import re
import subprocess


def run(*args):
    try:
        return subprocess.run(args, capture_output=True, text=True, timeout=3).stdout.strip()
    except (OSError, subprocess.SubprocessError):
        return ""


def os_name():
    try:
        with open("/etc/os-release") as file:
            values = dict(line.rstrip().split("=", 1) for line in file if "=" in line)
        return values.get("PRETTY_NAME", "").strip('"')
    except OSError:
        return ""


def cpu():
    try:
        with open("/proc/cpuinfo") as file:
            for line in file:
                if line.startswith("model name"):
                    return re.sub(r"\s+", " ", line.split(":", 1)[1]).strip()
    except OSError:
        pass
    return platform.processor()


def memory():
    try:
        with open("/proc/meminfo") as file:
            values = {line.split(":")[0]: int(line.split()[1]) for line in file}
        total, available = values["MemTotal"] / 1048576, values["MemAvailable"] / 1048576
        return f"{total:.1f} GB ({available:.1f} GB libres)", f"{total:.1f} GB ({available:.1f} GB available)"
    except (OSError, KeyError, ValueError):
        return "", ""


def gpu():
    lines = run("lspci").splitlines()
    names = [line.split(": ", 1)[1] for line in lines if re.search(r"VGA|3D controller|Display controller", line)]
    return "; ".join(re.sub(r"\s*\(rev \w+\)", "", name) for name in names)


def hyprland():
    try:
        data = json.loads(run("hyprctl", "version", "-j") or "{}")
        return data.get("tag") or data.get("version", "")
    except json.JSONDecodeError:
        return ""


mem_es, mem_en = memory()
with open("/proc/uptime") as file:
    uptime = int(float(file.read().split()[0]))
print(json.dumps({
    "hostname": platform.node(),
    "user": os.environ.get("USER", ""),
    "os": os_name(),
    "kernel": platform.release(),
    "architecture": platform.machine(),
    "cpu": cpu(),
    "cores": os.cpu_count(),
    "memory": [mem_es, mem_en],
    "gpu": gpu(),
    "hyprland": hyprland(),
    "quickshell": run("qs", "--version").split("\n")[0],
    "session": os.environ.get("XDG_SESSION_TYPE", ""),
    "uptime": uptime,
    "timezone": run("timedatectl", "show", "-p", "Timezone", "--value"),
}))
