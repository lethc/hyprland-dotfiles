"""Passive VPN status via NetworkManager; Proton CLI only for explicit actions."""
import json
import os
from pathlib import Path
import re
import subprocess
import sys

PRESETS = Path(__file__).resolve().parent.parent / 'state' / 'vpn-presets.json'
DEFAULT = {'name': 'Más rápido disponible', 'mode': 'fastest', 'value': ''}


def run(args, timeout=90):
    result = subprocess.run(['protonvpn', *args], stdin=subprocess.DEVNULL,
                            capture_output=True, text=True, timeout=timeout,
                            env={**os.environ, 'LC_ALL': 'C', 'NO_COLOR': '1'})
    output = re.sub(r'\x1b\[[0-9;]*m', '', result.stdout + result.stderr)
    if result.returncode:
        if any(term in output.lower() for term in ['sign in', 'signin', 'authentication required', 'not logged']):
            raise RuntimeError('Inicia sesión en tu cuenta de Proton para continuar.')
        lines = [line for line in output.splitlines() if line.startswith('Error:')]
        raise RuntimeError(lines[0][:400] if lines else 'Proton VPN no pudo completar la solicitud. Abre los ajustes avanzados para revisar la CLI.')
    return output


def read_cache(path):
    """Read only non-secret connection/server metadata; never import Proton SSO."""
    try:
        value = json.loads(path.read_text())
        return value if isinstance(value, dict) else {}
    except (OSError, ValueError):
        return {}


def nm_rows(text):
    # nmcli terse fields escape colons and backslashes.
    for line in text.splitlines():
        fields = re.split(r'(?<!\\):', line)
        if len(fields) == 4:
            yield [re.sub(r'\\(.)', r'\1', field) for field in fields]


def network_status():
    result = subprocess.run(
        ['nmcli', '--terse', '--escape', 'yes', '--fields',
         'UUID,TYPE,DEVICE,STATE', 'connection', 'show', '--active'],
        stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=5,
        env={**os.environ, 'LC_ALL': 'C'})
    if result.returncode:
        raise RuntimeError('No se pudo consultar el estado VPN en NetworkManager.')
    cache_dir = Path(os.environ.get('XDG_CACHE_HOME', str(Path.home() / '.cache'))) / 'Proton/VPN'
    cached = read_cache(cache_dir / 'connection/connection_persistence.json')
    state = {'connected': False, 'label': 'Disconnected', 'server': '',
             'serverId': '', 'location': '', 'protocol': '', 'load': '', 'signedIn': None}
    for uuid, kind, device, status in nm_rows(result.stdout):
        # Ignore kill-switch dummy interfaces, unrelated VPNs, and activating tunnels.
        if status != 'activated' or kind not in ('wireguard', 'vpn', 'tun'):
            continue
        matches_cache = uuid == cached.get('connection_id')
        if not matches_cache and device != 'proton0':
            continue
        server = cached.get('server', {}) if matches_cache else {}
        if not isinstance(server, dict):
            server = {}
        name = str(server.get('server_name') or '')
        protocol = str(cached.get('protocol') or kind) if matches_cache else kind
        location = ''
        catalog = read_cache(cache_dir / 'serverlist.json')
        entries = catalog.get('LogicalServers', [])
        if isinstance(entries, list) and name:
            for entry in entries:
                if isinstance(entry, dict) and entry.get('Name') == name:
                    location = ', '.join(str(entry[k]) for k in ('City', 'ExitCountry') if entry.get(k))
                    break
        state.update(connected=True, label='Connected', server=name or 'Proton VPN',
                     serverId=name, location=location, protocol=protocol)
        break
    return state


def validate(preset):
    name = str(preset.get('name', '')).strip()
    mode = preset.get('mode')
    value = str(preset.get('value', '')).strip()
    if not name or len(name) > 60 or mode not in ('fastest', 'country', 'server'):
        raise ValueError('Asigna un nombre al perfil y elige un tipo de conexión válido.')
    if mode == 'country' and not re.fullmatch('[A-Za-z]{2}', value):
        raise ValueError('Introduce un código de país de dos letras, como US o CH.')
    if mode == 'server' and not re.fullmatch('[A-Za-z0-9-]+#[0-9]+', value):
        raise ValueError('Introduce un ID de servidor de Proton, como US-FREE#111.')
    return {'name': name, 'mode': mode, 'value': value.upper() if mode != 'fastest' else ''}


def arguments(preset):
    p = validate(preset)
    return ['connect'] + (['--country', p['value']] if p['mode'] == 'country' else [p['value']] if p['mode'] == 'server' else [])


def presets():
    if not PRESETS.exists():
        return [DEFAULT]
    return [validate(p) for p in json.loads(PRESETS.read_text())]


def terminal(mode):
    if mode == 'signin':
        print('Inicio de sesión de Proton VPN · Proton gestiona la contraseña y el 2FA.\n')
        username = input('Usuario de Proton: ').strip()
        if username and not username.startswith('-'):
            subprocess.run(['protonvpn', 'signin', username])
        input('\nPulsa Enter para cerrar. Luego selecciona Conectar en Ajustes rápidos.')
        return
    options = ['netshield', 'kill-switch', 'port-forwarding', 'custom-dns',
               'vpn-accelerator', 'moderate-nat', 'ipv6', 'anonymous-crash-reports']
    while True:
        print('\nProton VPN · Ajustes avanzados\n')
        subprocess.run(['protonvpn', 'config', 'list'])
        for i, name in enumerate(options, 1):
            print(f'{i}. {name}')
        choice = input('\nElige el número de un ajuste, R para actualizar o Enter para cerrar: ').strip()
        if not choice:
            return
        if not choice.isdigit() or not 1 <= int(choice) <= len(options):
            continue
        option = options[int(choice)-1]
        subprocess.run(['protonvpn', 'config', 'set', option, '--help'])
        value = input('\nNuevo valor (Enter para cancelar): ').strip()
        if value and not value.startswith('-'):
            subprocess.run(['protonvpn', 'config', 'set', option, value])


def main():
    if len(sys.argv) == 2 and sys.argv[1] in ('signin', 'settings'):
        terminal(sys.argv[1])
        return
    try:
        request = json.loads(sys.stdin.readline())
        action = request.get('action', 'status')
        if action == 'save':
            data = [validate(p) for p in request['presets']]
            PRESETS.parent.mkdir(parents=True, exist_ok=True)
            temp = PRESETS.with_suffix('.tmp')
            temp.write_text(json.dumps(data, indent=2)+'\n')
            temp.replace(PRESETS)
        elif action == 'connect':
            run(arguments(request['preset']))
        elif action == 'disconnect':
            run(['disconnect'])
        elif action != 'status':
            raise ValueError('Acción de VPN desconocida.')
        state = network_status()
        print(json.dumps({'ok': True, 'state': state, 'presets': presets()}))
    except (RuntimeError, ValueError, OSError, subprocess.TimeoutExpired) as error:
        message = str(error) if isinstance(error, (RuntimeError, ValueError)) else 'Proton VPN no está disponible o agotó el tiempo de espera. Actualiza para comprobar su estado.'
        try:
            saved = presets()
        except (ValueError, OSError):
            saved = [DEFAULT]
        print(json.dumps({'ok': False, 'error': message, 'presets': saved,
                          'needsAuth': message.startswith('Inicia sesión en tu cuenta de Proton')}))


if __name__ == '__main__':
    main()
