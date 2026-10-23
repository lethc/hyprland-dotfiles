"""Shared, read-only CPU and home-filesystem readings for all bar monitors."""
import argparse
import json
from pathlib import Path
import shutil
import time


def cpu_sample(text):
    """The first eight counters exclude guest time already counted in user/nice."""
    line = text.splitlines()[0].split()
    if line[0] != 'cpu' or len(line) < 5:
        raise ValueError('Missing aggregate CPU counters')
    counters = list(map(int, line[1:9]))
    counters += [0] * (8 - len(counters))
    if any(value < 0 for value in counters):
        raise ValueError('Invalid CPU counter')
    return sum(counters), counters[3] + counters[4]


def cpu_percent(previous, current):
    if previous is None or current is None:
        return None
    total, idle = current[0] - previous[0], current[1] - previous[1]
    if total <= 0 or idle < 0 or idle > total:
        return None
    return round(100 * (total - idle) / total)


def read_cpu():
    try:
        return cpu_sample(Path('/proc/stat').read_text())
    except (OSError, ValueError, IndexError):
        return None


def read_disk(path):
    try:
        disk = shutil.disk_usage(path)
        if disk.total <= 0:
            return None
        return dict(path=str(path), total=disk.total, used=disk.used,
                    free=disk.free, percentage=round(100 * disk.used / disk.total))
    except OSError:
        return None


def stream(interval=2.0, once=False):
    previous = None
    disk = None
    next_disk = 0.0
    while True:
        current = read_cpu()
        now = time.monotonic()
        if now >= next_disk:
            disk = read_disk(Path.home())
            next_disk = now + 30
        print(json.dumps(dict(cpu=cpu_percent(previous, current), disk=disk)), flush=True)
        previous = current
        if once:
            return
        time.sleep(interval)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--once', action='store_true')
    args = parser.parse_args()
    stream(once=args.once)
