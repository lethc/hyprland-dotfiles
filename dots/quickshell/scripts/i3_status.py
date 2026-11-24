#!/usr/bin/env python3
"""i3status-style status line for the i3 desktop style.

Prints one JSON array per second: [{"name", "text", "color"}], where color is
"good", "degraded", "bad" or "" (normal). Modules and their formats come from
state/i3-status.json (edited in Settings) or else config/i3-status.json, re-read
when the file changes, so labels can be renamed without restarting anything.
Everything is read from /proc, /sys and sockets.

With "privacy" enabled, addresses and the Wi-Fi name are replaced by generic
values before they reach the bar, so the real ones never appear on screen.
"""
import array
import fcntl
import json
import os
import socket
import struct
import sys
import threading
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CONFIG = ROOT / 'config' / 'i3-status.json'
STATE = ROOT / 'state' / 'i3-status.json'
DEFAULT = {
    'interval': 5,
    # Generic stand-ins, unrelated to this machine or network.
    'privacy': {'enabled': True, 'ipv6': 'fe80::1', 'ip': '192.168.0.2', 'essid': 'Wi-Fi'},
    'modules': [
        {'type': 'ipv6', 'format_up': '%ip', 'format_down': 'no IPv6'},
        {'type': 'cpu_temperature', 'format': '%degrees °C', 'max_threshold': 75},
        {'type': 'disk', 'path': '/', 'format': '%avail', 'low_threshold': 10},
        {'type': 'wireless', 'format_up': 'W: (%quality at %essid) %ip', 'format_down': 'W: down'},
        {'type': 'ethernet', 'format_up': 'E: %ip (%speed)', 'format_down': 'E: down'},
        {'type': 'internet', 'format_up': 'Net: %latency ms', 'format_down': 'Net: offline',
         'slow_threshold': 250},
        # Filled in by the bar from the shared traffic readings. One row like the
        # rest of the line; "layout": "stacked" puts ↓ over ↑, "auto" stacks when it fits.
        {'type': 'network_speed', 'format_download': '↓ %down', 'format_upload': '↑ %up', 'layout': 'inline'},
        {'type': 'battery', 'format': '%status %percentage %remaining', 'low_threshold': 10},
        {'type': 'load', 'format': '%1min', 'max_threshold': 5},
        {'type': 'memory', 'format': '%used | %avail', 'threshold_degraded': '10%'},
        # Filled in by the bar from the shared audio state (as in other styles).
        {'type': 'volume', 'format': '♪: %volume', 'format_muted': '♪: muted (%volume)'},
        {'type': 'tztime', 'format': '%Y-%m-%d %H:%M:%S'},
    ],
}


def read(path, default=''):
    try:
        return Path(path).read_text().strip()
    except OSError:
        return default


def fill(template, values):
    # Longest placeholders first so %percentage is not eaten by %p-style keys.
    for key in sorted(values, key=len, reverse=True):
        template = template.replace('%' + key, str(values[key]))
    return template


def size(n):
    for unit in ('B', 'KiB', 'MiB', 'GiB', 'TiB'):
        if n < 1024 or unit == 'TiB':
            return f'{n:.1f} {unit}'
        n /= 1024


def interface_ip(name):
    try:
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
            packed = fcntl.ioctl(s.fileno(), 0x8915, struct.pack('256s', name[:15].encode()))  # SIOCGIFADDR
            return socket.inet_ntoa(packed[20:24])
    except OSError:
        return ''


def essid(name):
    try:
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
            buffer = array.array('b', b'\0' * 33)
            address, _ = buffer.buffer_info()
            request = struct.pack('16sPHH', name[:15].encode(), address, 33, 0)
            result = fcntl.ioctl(s.fileno(), 0x8B1B, request)  # SIOCGIWESSID
            length = struct.unpack('16sPHH', result)[2]
            return buffer.tobytes()[:length].decode(errors='replace').strip('\0')
    except OSError:
        return ''


def interfaces(wireless):
    found = []
    for path in sorted(Path('/sys/class/net').iterdir()):
        if path.name == 'lo' or not (path / 'device').exists():
            continue
        if (path / 'wireless').exists() == wireless:
            found.append(path.name)
    return found


PRIVACY = {}


def private(key, value):
    """The generic stand-in for `value` while privacy is on."""
    if PRIVACY.get('enabled') and value:
        return str(PRIVACY.get(key) or DEFAULT['privacy'][key])
    return value


def ipv6(module):
    try:
        with socket.socket(socket.AF_INET6, socket.SOCK_DGRAM) as s:
            s.connect(('2001:4860:4860::8888', 53))
            return fill(module.get('format_up', '%ip'), {'ip': private('ipv6', s.getsockname()[0])}), 'good'
    except OSError:
        return module.get('format_down', 'no IPv6'), 'bad'


def cpu_temperature(module):
    degrees = None
    for hwmon in Path('/sys/class/hwmon').glob('hwmon*'):
        if read(hwmon / 'name') in ('k10temp', 'coretemp', 'zenpower', 'cpu_thermal'):
            value = read(hwmon / 'temp1_input')
            if value.isdigit():
                degrees = int(value) // 1000
                break
    if degrees is None:
        value = read('/sys/class/thermal/thermal_zone0/temp')
        if not value.isdigit():
            return None
        degrees = int(value) // 1000
    color = 'bad' if degrees >= module.get('max_threshold', 75) else ''
    return fill(module.get('format', '%degrees °C'), {'degrees': degrees}), color


def disk(module):
    try:
        st = os.statvfs(module.get('path', '/'))
    except OSError:
        return None
    total, free, avail = st.f_blocks * st.f_frsize, st.f_bfree * st.f_frsize, st.f_bavail * st.f_frsize
    used = total - free
    percent = avail * 100 / total if total else 0
    values = {'avail': size(avail), 'free': size(free), 'used': size(used), 'total': size(total),
              'percentage_avail': f'{percent:.1f}%', 'percentage_used': f'{100 - percent:.1f}%'}
    color = 'bad' if percent < module.get('low_threshold', 10) else ''
    return fill(module.get('format', '%avail'), values), color


def wireless(module):
    names = interfaces(True)
    if not names:
        return None
    name = names[0]
    if read(f'/sys/class/net/{name}/operstate') != 'up':
        return module.get('format_down', 'W: down'), 'bad'
    quality = ''
    for line in read('/proc/net/wireless').splitlines():
        if line.strip().startswith(name + ':'):
            link = float(line.split()[2].rstrip('.'))
            quality = f'{min(100, round(link * 100 / 70)):03d}%'
    values = {'ip': private('ip', interface_ip(name)) or 'no IP', 'quality': quality or '?',
              'essid': private('essid', essid(name)) or '?', 'interface': name}
    return fill(module.get('format_up', 'W: (%quality at %essid) %ip'), values), 'good'


def ethernet(module):
    names = interfaces(False)
    if not names:
        return None
    name = names[0]
    if read(f'/sys/class/net/{name}/operstate') != 'up':
        return module.get('format_down', 'E: down'), 'bad'
    speed = read(f'/sys/class/net/{name}/speed')
    values = {'ip': private('ip', interface_ip(name)) or 'no IP', 'interface': name,
              'speed': f'{speed} Mbit/s' if speed.lstrip('-').isdigit() and int(speed) > 0 else '?'}
    return fill(module.get('format_up', 'E: %ip (%speed)'), values), 'good'


# Real reachability, not just a link: a TCP handshake with well-known public
# resolvers. Measured in a thread so a dead network never stalls the clock.
INTERNET_HOSTS = (('1.1.1.1', 443), ('8.8.8.8', 53), ('9.9.9.9', 443))
internet_state = {'latency': None, 'checked': False}


def measure_internet():
    best = None
    for host in INTERNET_HOSTS:
        start = time.monotonic()
        try:
            with socket.create_connection(host, timeout=1.5):
                best = round((time.monotonic() - start) * 1000)
                break
        except OSError:
            continue
    internet_state.update(latency=best, checked=True)


def internet_worker():
    while True:
        measure_internet()
        time.sleep(max(2, int(INTERNET_INTERVAL[0])))


INTERNET_INTERVAL = [5]
internet_thread = []


def internet(module):
    if not internet_thread:  # Started on first use; never when the module is off.
        thread = threading.Thread(target=internet_worker, daemon=True)
        internet_thread.append(thread)
        thread.start()
    if not internet_state['checked']:
        return module.get('format_checking', 'Net: …'), ''
    latency = internet_state['latency']
    if latency is None:
        return module.get('format_down', 'Net: offline'), 'bad'
    slow = latency >= module.get('slow_threshold', 250)
    return fill(module.get('format_up', 'Net: %latency ms'), {'latency': latency}), 'degraded' if slow else 'good'


def battery(module):
    batteries = sorted(Path('/sys/class/power_supply').glob('BAT*'))
    if not batteries:
        return None
    base = batteries[0]
    percent = read(base / 'capacity')
    if not percent.isdigit():
        return None
    percent = int(percent)
    raw = read(base / 'status')
    status = {'Charging': 'CHR', 'Discharging': 'BAT', 'Full': 'FULL', 'Not charging': 'IDLE'}.get(raw, 'UNK')
    remaining = ''
    now = read(base / 'energy_now') or read(base / 'charge_now')
    rate = read(base / 'power_now') or read(base / 'current_now')
    full = read(base / 'energy_full') or read(base / 'charge_full')
    if now.isdigit() and rate.isdigit() and int(rate) > 0 and status in ('BAT', 'CHR'):
        hours = (int(now) if status == 'BAT' else int(full or now) - int(now)) / int(rate)
        remaining = f'{int(hours):02d}:{int(hours * 60) % 60:02d}'
    values = {'status': status, 'percentage': f'{percent}%', 'remaining': remaining}
    color = ''
    if status == 'BAT' and percent <= module.get('low_threshold', 10):
        color = 'bad'
    elif status == 'CHR':
        color = 'good'
    return ' '.join(fill(module.get('format', '%status %percentage %remaining'), values).split()), color


def load(module):
    one, five, fifteen = os.getloadavg()
    color = 'bad' if one > module.get('max_threshold', 5) else ''
    values = {'1min': f'{one:.2f}', '5min': f'{five:.2f}', '15min': f'{fifteen:.2f}'}
    return fill(module.get('format', '%1min'), values), color


def memory(module):
    info = {}
    for line in read('/proc/meminfo').splitlines():
        key, _, rest = line.partition(':')
        info[key] = int(rest.split()[0]) * 1024 if rest.split() else 0
    total, avail = info.get('MemTotal', 0), info.get('MemAvailable', 0)
    if not total:
        return None
    used = total - avail
    values = {'total': size(total), 'used': size(used), 'avail': size(avail), 'free': size(info.get('MemFree', 0)),
              'percentage_used': f'{used * 100 / total:.1f}%', 'percentage_avail': f'{avail * 100 / total:.1f}%'}
    threshold = str(module.get('threshold_degraded', '10%')).rstrip('%')
    color = 'degraded' if threshold.replace('.', '').isdigit() and avail * 100 / total < float(threshold) else ''
    return fill(module.get('format', '%used | %avail'), values), color


def volume(module):
    # Quickshell already polls the audio state once a second for every bar;
    # the block only carries the formats, the bar fills in %volume.
    return module.get('format', '♪: %volume'), ''


def network_speed(module):
    # The bar owns the readings (one shared poller for every bar); the block
    # only carries the formats and the layout.
    return module.get('format_download', '↓ %down'), ''


def tztime(module):
    return time.strftime(module.get('format', '%Y-%m-%d %H:%M:%S')), ''


PROBES = {f.__name__: f for f in (ipv6, cpu_temperature, disk, wireless, ethernet, internet, network_speed, battery, load, memory, volume, tztime)}
FAST = {'tztime'}  # Refreshed every second; the rest every `interval` seconds.


def with_new_modules(data):
    """Adds default modules a saved copy predates, at their default place."""
    present = {m.get('type') for m in data['modules'] if isinstance(m, dict)}
    for index, module in enumerate(DEFAULT['modules']):
        if module['type'] not in present:
            data['modules'].insert(min(index, len(data['modules'])), dict(module))
    return data


def load_config(previous):
    for path in (STATE, CONFIG):
        try:
            data = json.loads(path.read_text())
            if isinstance(data, dict) and isinstance(data.get('modules'), list):
                return with_new_modules(data)
        except (OSError, ValueError):
            continue
    return previous or DEFAULT


def stamp():
    """Changes whenever either file is created, edited or removed."""
    result = []
    for path in (STATE, CONFIG):
        try:
            result.append(path.stat().st_mtime)
        except OSError:
            result.append(None)
    return tuple(result)


def main():
    config, seen, cache, last_slow = None, None, {}, 0
    while True:
        current = stamp()
        if config is None or current != seen:
            config, seen, last_slow = load_config(config), current, 0
            privacy = config.get('privacy')
            PRIVACY.clear()
            PRIVACY.update(privacy if isinstance(privacy, dict) else DEFAULT['privacy'])
        interval = max(1, int(config.get('interval', 5)))
        INTERNET_INTERVAL[0] = interval
        now = time.monotonic()
        slow = now - last_slow >= interval
        if slow:
            last_slow = now
        blocks = []
        for index, module in enumerate(config['modules']):
            kind = module.get('type') if isinstance(module, dict) else None
            if isinstance(module, dict) and module.get('enabled') is False:
                continue
            probe = PROBES.get(kind)
            if not probe:
                continue
            if slow or kind in FAST or index not in cache:
                try:
                    cache[index] = probe(module)
                except Exception:  # A broken probe must not stop the bar.
                    cache[index] = None
            if cache[index]:
                text, color = cache[index]
                block = {'name': kind, 'text': text, 'color': color}
                if kind == 'network_speed':
                    block['speed'] = {'down': module.get('format_download', '↓ %down'),
                                      'up': module.get('format_upload', '↑ %up'),
                                      'layout': module.get('layout', 'inline')}
                if kind == 'volume':
                    block['muted'] = module.get('format_muted', '♪: muted (%volume)')
                blocks.append(block)
        sys.stdout.write(json.dumps(blocks, ensure_ascii=False) + '\n')
        sys.stdout.flush()
        time.sleep(1 - time.time() % 1)


if __name__ == '__main__':
    try:
        main()
    except (BrokenPipeError, KeyboardInterrupt):
        pass
