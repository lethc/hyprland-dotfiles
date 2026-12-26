#!/usr/bin/env python3
"""Layout-only Quickshell prompt, with the previous layout selected first."""
import fcntl
import importlib.util
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent


def load(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


backend = load('workspace_layout_backend', HERE / 'workspace-layout.py')
menu = load('layout_menu_client', HERE / 'menu-client.py')


def state_root():
    return Path(os.environ.get('XDG_STATE_HOME', str(Path.home() / '.local/state')))


def read_history(path):
    try:
        data = json.loads(path.read_text())
        return data if isinstance(data, dict) else {}
    except (OSError, ValueError):
        return {}


def ordered_modes(history, current):
    saved = history.get('recent', [])
    if not isinstance(saved, list):
        saved = []
    result = []
    for mode in [*saved, *backend.MODES]:
        if mode in backend.MODES and mode != current and mode not in result:
            result.append(mode)
    return result + [current]


def context_key(request):
    return json.dumps([os.environ.get('HYPRLAND_INSTANCE_SIGNATURE', ''), request['monitor'],
                       request.get('workspaceId', request.get('workspaceAddress')), request['workspace']], ensure_ascii=False)


def current_mode(request, history):
    observed = backend.status(request)
    contexts = history.get('contexts', {})
    saved = contexts.get(context_key(request), {}) if isinstance(contexts, dict) else {}
    if observed['mode'] == 'beside':
        return observed['mode'], observed['nativeMode']
    # Explicit native layouts also remain selected on empty workspaces. Ignore
    # this cache if the compositor session/native layout changed meanwhile.
    if (not observed['hasTiled'] and isinstance(saved, dict)
            and saved.get('mode') in backend.MODES and saved['mode'] != 'beside' and saved.get('native') == observed['nativeMode']):
        return saved['mode'], observed['nativeMode']
    return observed['mode'], observed['nativeMode']


def save_history(path, request, chosen, previous, native):
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.with_suffix('.lock').open('a') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        data = read_history(path)
        recent = []
        for mode in [chosen, previous, *ordered_modes(data, previous)]:
            if mode in backend.MODES and mode not in recent:
                recent.append(mode)
        data['recent'] = recent
        contexts = data.get('contexts', {})
        contexts = dict(contexts) if isinstance(contexts, dict) else {}
        key = context_key(request)
        contexts.pop(key, None)
        contexts[key] = {'mode': chosen, 'native': native if chosen in ('auto', 'beside') else chosen}
        data['contexts'] = dict(list(contexts.items())[-128:])
        pending = None
        try:
            with tempfile.NamedTemporaryFile(mode='w', dir=path.parent, delete=False) as stream:
                pending = Path(stream.name)
                json.dump(data, stream, ensure_ascii=False, indent=2)
                stream.flush()
                os.fsync(stream.fileno())
            os.replace(pending, path)
        finally:
            if pending:
                pending.unlink(missing_ok=True)


def english():
    saved = read_history(state_root() / 'hypr-language/current.json')
    return saved.get('code') == 'en_GB' if saved.get('code') in ('es', 'en_GB') else os.environ.get('LANG', '').startswith('en')


def main():
    monitor = next((m for m in backend.query('monitors') if m.get('focused') and not m.get('disabled')), None)
    if not monitor:
        raise ValueError('No active monitor')
    workspace = monitor.get('specialWorkspace') or {}
    if not workspace.get('name') or workspace['name'] == 'special:quickshell-dock':
        workspace = monitor['activeWorkspace']
    request = {'monitor': monitor['name'], 'workspace': workspace['name']}
    if 'id' in workspace:
        request['workspaceId'] = workspace['id']
    else:
        request['workspaceAddress'] = workspace['address']
    path = state_root() / 'hypr/workspace-layout-history.json'
    history = read_history(path)
    current, native = current_mode(request, history)
    choices = ordered_modes(history, current)
    if current != 'beside' and not backend.has_widget(request['monitor']):
        choices.remove('beside')
    en = english()
    labels = {'auto': 'Floating (cascade)' if en else 'Flotante (cascada)',
              'beside': 'Floating beside the widget' if en else 'Flotante junto al widget',
              'dwindle': 'Dwindle', 'master': 'Master', 'scrolling': 'Scrolling', 'monocle': 'Monocle'}
    lines = [labels[m] + ((' · current' if en else ' · actual') if m == current else '') for m in choices]
    # Anchor the prompt to the same output whose workspace was captured above.
    menu.focused_monitor = lambda: request['monitor']
    value = menu.choose(lines, prompt='Workspace layout' if en else 'Layout del espacio', indices=True)
    if value is None:
        return 0
    index = int(value)
    if not 0 <= index < len(choices):
        raise ValueError('Invalid layout selection')
    chosen = choices[index]
    if chosen == current:
        return 0
    previous, native = current_mode(request, history)
    result = backend.apply({**request, 'action': 'set', 'mode': chosen})
    if not result.get('ok'):
        raise ValueError(result.get('error', 'Could not change layout'))
    save_history(path, request, chosen, previous, native)
    return 0


if __name__ == '__main__':
    try:
        sys.exit(main())
    except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError) as error:
        print(f'workspace-layout-picker: {error}', file=sys.stderr)
        subprocess.run(['notify-send', 'Quickshell', str(error)], check=False)
        sys.exit(2)
