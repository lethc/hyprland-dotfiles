"""Shared, read-only CPU, disk and network readings for all bar monitors."""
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


def default_interface(ipv4, ipv6):
    """Prefer the lowest-metric IPv4 default and fall back to an IPv6 default."""
    routes = []
    for line in ipv4.splitlines():
        fields = line.split()
        if len(fields) >= 8 and fields[1] == fields[7] == '00000000' and fields[0] != 'lo':
            flags = int(fields[3], 16)
            if flags & 1 and not flags & 0x200:
                routes.append((int(fields[6]), fields[0]))
    if routes:
        return min(routes, key=lambda route: route[0])[1]
    for line in ipv6.splitlines():
        fields = line.split()
        if len(fields) == 10 and fields[0] == '0' * 32 and fields[1] == '00' and fields[-1] != 'lo':
            flags = int(fields[8], 16)
            if flags & 1 and not flags & 0x200:
                routes.append((int(fields[5], 16), fields[-1]))
    return min(routes, key=lambda route: route[0])[1] if routes else None


def network_counters(text, interface):
    for line in text.splitlines():
        name, separator, counters = line.rpartition(':')
        if separator and name.strip() == interface:
            fields = counters.split()
            if len(fields) >= 16:
                return interface, int(fields[0]), int(fields[8])
    return None


def read_network():
    try:
        routes = Path('/proc/net/route').read_text()
        try:
            ipv6 = Path('/proc/net/ipv6_route').read_text()
        except FileNotFoundError:
            ipv6 = ''
        interface = default_interface(routes, ipv6)
        return network_counters(Path('/proc/net/dev').read_text(), interface) if interface else None
    except (OSError, ValueError):
        return None


def network_rates(previous, current, elapsed):
    if current is None:
        return None
    result = dict(interface=current[0], download=None, upload=None)
    if previous is None or previous[0] != current[0] or elapsed <= 0:
        return result
    received, sent = current[1] - previous[1], current[2] - previous[2]
    if received >= 0 and sent >= 0:
        result.update(download=round(received * 8 / elapsed), upload=round(sent * 8 / elapsed))
    return result


def stream(interval=2.0, once=False):
    previous = None
    previous_network = None
    previous_time = 0.0
    disk = None
    next_disk = 0.0
    while True:
        current = read_cpu()
        network = read_network()
        now = time.monotonic()
        if now >= next_disk:
            disk = read_disk(Path.home())
            next_disk = now + 30
        print(json.dumps(dict(cpu=cpu_percent(previous, current), disk=disk,
                              network=network_rates(previous_network, network, now - previous_time))), flush=True)
        previous = current
        previous_network = network
        previous_time = now
        if once:
            return
        time.sleep(interval)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--once', action='store_true')
    args = parser.parse_args()
    stream(once=args.once)
