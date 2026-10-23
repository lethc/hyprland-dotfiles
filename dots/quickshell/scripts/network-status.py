"""Read physical network state without scanning or changing connections."""
import json
import os
import subprocess


def read(*args):
    return subprocess.run(['nmcli', *args], capture_output=True, text=True,
                          timeout=3, check=True, env={**os.environ, 'LC_ALL': 'C'}).stdout.strip()


def classify(devices, signal, radio):
    # Prefer wired connectivity when both physical connections are active.
    # VPN/loopback/bridge devices are deliberately not mistaken for Ethernet.
    connected = [d for d in devices if d[2].startswith('connected')]
    if any(d[1] == 'ethernet' for d in connected):
        return {'icon': 'lan', 'connected': True, 'kind': 'ethernet'}
    if any(d[1] == 'wifi' for d in connected):
        icon = 'signal_wifi_4_bar' if signal >= 75 else 'network_wifi_3_bar' if signal >= 50 else 'network_wifi_2_bar' if signal >= 25 else 'network_wifi_1_bar'
        return {'icon': icon, 'connected': True, 'kind': 'wifi', 'signal': signal}
    if any(d[1] in ('wifi', 'ethernet') and d[2].startswith('connecting') for d in devices):
        return {'icon': 'sync', 'connected': False, 'kind': 'connecting'}
    return {'icon': 'wifi_off' if radio == 'disabled' else 'signal_wifi_off', 'connected': False, 'kind': 'disconnected'}


def main():
    try:
        devices = [line.rsplit(':', 2) for line in read('-t', '-f', 'DEVICE,TYPE,STATE', 'device').splitlines()]
        signal = 0
        if any(d[1] == 'wifi' and d[2].startswith('connected') for d in devices):
            rows = read('-t', '-f', 'IN-USE,SIGNAL', 'device', 'wifi', 'list', '--rescan', 'no')
            signal = max([int(line.split(':')[1]) for line in rows.splitlines() if line.startswith('*:')] or [0])
        result = classify(devices, signal, read('radio', 'wifi'))
    except (OSError, subprocess.SubprocessError, ValueError, IndexError):
        result = {'icon': 'help_outline', 'connected': False, 'kind': 'unknown'}
    print(json.dumps(result))


if __name__ == '__main__':
    main()
