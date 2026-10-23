"""NetworkManager adapter for the Wi-Fi flyout. JSON in/out; no shell."""
import json
import os
import subprocess
import sys


def nm(*args, secret=None):
    result = subprocess.run(['nmcli', '--colors', 'no', '--wait', '25', *args],
                            input=secret, text=True, capture_output=True, timeout=35,
                            env={**os.environ, 'LC_ALL': 'C'})
    if result.returncode:
        # Do not echo command output: authentication prompts can contain secrets.
        errors = {3: 'La operación agotó el tiempo de espera. Inténtalo otra vez.',
                  4: 'No se pudo conectar. Revisa la contraseña y la señal.',
                  8: 'NetworkManager no está en ejecución.'}
        raise RuntimeError(errors.get(result.returncode,
                           'NetworkManager no pudo completar la acción. Revisa los ajustes avanzados o los permisos del adaptador.'))
    return result.stdout.strip()


def fields(line):
    out, part, escaped = [], '', False
    for char in line:
        if escaped:
            part += char
            escaped = False
        elif char == '\\':
            escaped = True
        elif char == ':':
            out.append(part)
            part = ''
        else:
            part += char
    out.append(part)
    return out


def snapshot():
    enabled = nm('radio', 'wifi') == 'enabled'
    devices = [fields(line) for line in nm('-t', '-f', 'DEVICE,TYPE,STATE', 'device').splitlines()]
    adapters = [d[0] for d in devices if len(d) == 3 and d[1] == 'wifi']
    saved = {}
    for line in nm('-t', '-f', 'UUID,TYPE', 'connection', 'show').splitlines():
        uuid, kind = fields(line)
        if kind == '802-11-wireless':
            ssid = nm('-e', 'no', '-g', '802-11-wireless.ssid', 'connection', 'show', uuid)
            saved[ssid] = uuid
    networks = {}
    if enabled and adapters:
        for line in nm('-t', '-f', 'IN-USE,SSID,BSSID,SIGNAL,SECURITY,DEVICE', 'device', 'wifi', 'list', '--rescan', 'no').splitlines():
            active, ssid, bssid, signal, security, device = fields(line)
            if not ssid:
                continue  # Hidden SSIDs are configured through advanced settings.
            key = device + ':' + ssid + ':' + security
            item = dict(key=key, ssid=ssid, bssid=bssid, signal=int(signal),
                        security=security, device=device, connected=active == '*',
                        saved=saved.get(ssid, ''), enterprise='802.1X' in security)
            previous = networks.get(key)
            if previous is None or item['connected'] or (not previous['connected'] and item['signal'] > previous['signal']):
                networks[key] = item
    return dict(enabled=enabled, adapters=adapters,
                networks=sorted(networks.values(), key=lambda n: (not n['connected'], -n['signal'], n['ssid'])))


def main():
    request = json.loads(sys.stdin.readline())
    action = request.get('action', 'status')
    try:
        if action == 'toggle':
            nm('radio', 'wifi', 'on' if request['enabled'] else 'off')
        elif action == 'open':
            if nm('radio', 'wifi') == 'enabled':
                try:
                    nm('device', 'wifi', 'rescan')
                except RuntimeError:
                    pass  # Show cached results if a scan is rate-limited.
        elif action == 'scan':
            nm('device', 'wifi', 'rescan')
        elif action == 'disconnect':
            nm('device', 'disconnect', request['network']['device'])
        elif action == 'connect':
            network = request['network']
            password = request.get('password', '')
            if network.get('saved') and not password:
                nm('connection', 'up', 'uuid', network['saved'], 'ifname', network['device'])
            else:
                # Password travels only through stdin, never argv or a file.
                nm('--ask', 'device', 'wifi', 'connect', network['bssid'], 'ifname', network['device'],
                   secret=password + '\n')
        elif action != 'status':
            raise RuntimeError('Acción de Wi-Fi desconocida.')
        print(json.dumps({'ok': True, 'state': snapshot()}))
    except (RuntimeError, subprocess.TimeoutExpired, OSError) as error:
        message = str(error) if isinstance(error, RuntimeError) else 'Wi-Fi no está disponible o tardó demasiado en responder. Inténtalo otra vez.'
        print(json.dumps({'ok': False, 'error': message}))


if __name__ == '__main__':
    main()
