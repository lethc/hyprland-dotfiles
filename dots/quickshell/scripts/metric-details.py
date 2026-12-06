"""Read-only detail readings for one bar metric popup: cpu, ram, disk or network.

Prints one JSON object with raw numbers (bytes, percentages, hertz); the popup
formats and translates them. Missing sensors are omitted, never reported as 0.
"""
import json
import os
from pathlib import Path
import shutil
import sys
import time

REAL_FILESYSTEMS = {'ext2', 'ext3', 'ext4', 'btrfs', 'xfs', 'f2fs', 'zfs', 'bcachefs', 'jfs', 'reiserfs',
                    'vfat', 'exfat', 'ntfs', 'ntfs3', 'fuseblk', 'nfs', 'nfs4', 'cifs', 'smb3', 'hfsplus', 'apfs'}
TOP = 5


def read(path):
    try:
        return Path(path).read_text().strip()
    except OSError:
        return ''


def number(path):
    try:
        return float(read(path))
    except ValueError:
        return None


def meminfo(text):
    values = {}
    for line in text.splitlines():
        key, _, rest = line.partition(':')
        fields = rest.split()
        if fields:
            values[key] = int(fields[0]) * 1024
    return values


def cpu_counters(text):
    """Per-line (total, idle) for the aggregate and each logical CPU."""
    result = []
    for line in text.splitlines():
        fields = line.split()
        if not fields or not fields[0].startswith('cpu'):
            break
        counters = list(map(int, fields[1:9]))
        counters += [0] * (8 - len(counters))
        result.append((sum(counters), counters[3] + counters[4]))
    return result


def busy(previous, current):
    total, idle = current[0] - previous[0], current[1] - previous[1]
    if total <= 0 or idle < 0 or idle > total:
        return None
    return round(100 * (total - idle) / total, 1)


def process_ticks():
    """pid -> (command, utime + stime) for every readable process."""
    result = {}
    for entry in Path('/proc').iterdir():
        if not entry.name.isdigit():
            continue
        try:
            text = (entry / 'stat').read_text()
        except OSError:
            continue
        # The command is parenthesised and may itself contain spaces or ')'.
        left, right = text.find('('), text.rfind(')')
        fields = text[right + 2:].split()
        try:
            result[entry.name] = (text[left + 1:right], int(fields[11]) + int(fields[12]))
        except (IndexError, ValueError):
            continue
    return result


def frequencies():
    current, limit = [], []
    for cpu in Path('/sys/devices/system/cpu').glob('cpu[0-9]*/cpufreq'):
        now, top = number(cpu / 'scaling_cur_freq'), number(cpu / 'cpuinfo_max_freq')
        if now is not None:
            current.append(now * 1000)
        if top is not None:
            limit.append(top * 1000)
    return current, limit


def temperature():
    readings = []
    for sensor in Path('/sys/class/hwmon').glob('hwmon*'):
        if read(sensor / 'name') in ('coretemp', 'k10temp', 'zenpower', 'cpu_thermal'):
            readings += [v / 1000 for p in sensor.glob('temp*_input') if (v := number(p)) is not None]
    return max(readings) if readings else None


def cpu():
    first, ticks_first = cpu_counters(read('/proc/stat')), process_ticks()
    time.sleep(0.3)
    second, ticks_second = cpu_counters(read('/proc/stat')), process_ticks()
    usage = [busy(a, b) for a, b in zip(first, second)]
    threads = max(1, len(usage) - 1)
    # Ticks of one process against the ticks one core produced in the interval.
    per_core = max(1, (second[0][0] - first[0][0]) / threads)
    processes = sorted(
        ({'name': name, 'percent': round(100 * (ticks - ticks_first[pid][1]) / per_core, 1)}
         for pid, (name, ticks) in ticks_second.items() if pid in ticks_first and pid != str(os.getpid())),
        key=lambda item: item['percent'], reverse=True)[:TOP]
    current, limit = frequencies()
    model = next((line.split(':', 1)[1].strip() for line in read('/proc/cpuinfo').splitlines()
                  if line.startswith('model name')), '')
    load = read('/proc/loadavg').split()[:3]
    result = dict(model=model, threads=threads, total=usage[0] if usage else None, cores=usage[1:],
                  processes=[p for p in processes if p['percent'] > 0],
                  load=[float(v) for v in load], uptime=float(read('/proc/uptime').split()[0] or 0))
    if current:
        result['frequency'] = sum(current) / len(current)
        result['frequencyMax'] = max(current)
    if limit:
        result['frequencyLimit'] = max(limit)
    governor = read('/sys/devices/system/cpu/cpu0/cpufreq/scaling_governor')
    if governor:
        result['governor'] = governor
    heat = temperature()
    if heat is not None:
        result['temperature'] = heat
    return result


def ram():
    mem = meminfo(read('/proc/meminfo'))
    total, available = mem['MemTotal'], mem['MemAvailable']
    processes = []
    for entry in Path('/proc').iterdir():
        if not entry.name.isdigit():
            continue
        status = read(entry / 'status')
        name, rss = '', 0
        for line in status.splitlines():
            if line.startswith('Name:'):
                name = line.split(':', 1)[1].strip()
            elif line.startswith('VmRSS:'):
                rss = int(line.split()[1]) * 1024
        if rss:
            processes.append({'name': name, 'bytes': rss})
    processes.sort(key=lambda item: item['bytes'], reverse=True)
    return dict(total=total, used=total - available, available=available, free=mem.get('MemFree', 0),
                cached=mem.get('Cached', 0) + mem.get('SReclaimable', 0), buffers=mem.get('Buffers', 0),
                shared=mem.get('Shmem', 0), swapTotal=mem.get('SwapTotal', 0),
                swapUsed=mem.get('SwapTotal', 0) - mem.get('SwapFree', 0), processes=processes[:TOP])


def mounts(text):
    """Real filesystems, one entry per backing device (btrfs subvolumes repeat it)."""
    seen, result = set(), []
    for line in text.splitlines():
        fields = line.split()
        if len(fields) < 3:
            continue
        device, point, kind = fields[0], fields[1].replace('\\040', ' '), fields[2]
        if kind not in REAL_FILESYSTEMS or device in seen:
            continue
        seen.add(device)
        result.append((device, point, kind))
    return result


def disk():
    home = str(Path.home())
    volumes = []
    for device, point, kind in mounts(read('/proc/mounts')):
        try:
            usage = shutil.disk_usage(point)
        except OSError:
            continue
        if usage.total <= 0:
            continue
        volumes.append(dict(mount=point, device=device, type=kind, total=usage.total, used=usage.used,
                            free=usage.free, percentage=round(100 * usage.used / usage.total),
                            system=point == '/', home=point == home))
    volumes.sort(key=lambda v: (not v['system'], not v['home'], v['mount']))
    # The filesystem holding $HOME may be a plain directory of "/".
    if volumes and not any(v['home'] for v in volumes):
        try:
            holder = next(v for v in volumes if os.stat(v['mount']).st_dev == os.stat(home).st_dev)
            holder['home'] = True
        except (StopIteration, OSError):
            pass
    return dict(volumes=volumes)


def network():
    interface = ''
    for line in read('/proc/net/route').splitlines()[1:]:
        fields = line.split()
        if len(fields) > 7 and fields[1] == '00000000' and fields[0] != 'lo':
            interface = fields[0]
            break
    if not interface:
        return dict(interface='')
    base = Path('/sys/class/net') / interface
    speed = number(base / 'speed')
    result = dict(interface=interface, state=read(base / 'operstate'), wireless=(base / 'wireless').exists())
    if speed is not None and speed > 0:
        result['speed'] = speed * 1_000_000
    for key, name in (('received', 'rx_bytes'), ('sent', 'tx_bytes')):
        value = number(base / 'statistics' / name)
        if value is not None:
            result[key] = int(value)
    return result


KINDS = {'cpu': cpu, 'ram': ram, 'disk': disk, 'network': network}

if __name__ == '__main__':
    try:
        print(json.dumps(KINDS[sys.argv[1]]()))
    except (IndexError, KeyError):
        print(json.dumps({'error': 'unknown metric'}))
        sys.exit(2)
    except (OSError, ValueError):
        print(json.dumps({'error': 'unavailable'}))
