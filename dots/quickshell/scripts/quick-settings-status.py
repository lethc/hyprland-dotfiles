import json
import os
import subprocess

def read(*args):
    try:
        result = subprocess.run(args, capture_output=True, text=True, timeout=2,
                                env={**os.environ, 'LC_ALL': 'C'})
        return result.stdout.strip() if result.returncode == 0 else None
    except (OSError, subprocess.TimeoutExpired):
        return None

wifi = read('nmcli', 'radio', 'wifi')
network = None
# Only a Wi-Fi connection belongs on the Wi-Fi tile (never a VPN or Ethernet).
devices = read('nmcli', '-t', '-f', 'DEVICE,TYPE', 'device')
for device in (devices or '').splitlines():
    if device.endswith(':wifi'):
        name = read('nmcli', '-g', 'GENERAL.CONNECTION', 'device', 'show', device.rsplit(':', 1)[0])
        if name and name != '--':
            network = name
            break
mic = read('wpctl', 'get-volume', '@DEFAULT_AUDIO_SOURCE@')
uptime = read('cut', '-d', ' ', '-f', '1', '/proc/uptime')
print(json.dumps({'wifi': None if wifi is None else wifi == 'enabled',
                  'network': (network or 'Not connected').splitlines()[0],
                  'micMuted': None if mic is None else '[MUTED]' in mic,
                  'uptime': int(float(uptime or 0))}))
