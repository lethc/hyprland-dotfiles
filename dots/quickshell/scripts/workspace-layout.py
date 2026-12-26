"""Choose a workspace layout, guarding the active workspace on its output."""
import json
import subprocess
import sys

MODES = ('auto', 'beside', 'dwindle', 'scrolling', 'master', 'monocle')

def query(name):
    return json.loads(subprocess.check_output(['hyprctl', '-j', name], text=True, timeout=5))

def lua_string(text):
    # Encode arbitrary workspace names as UTF-8 Lua byte escapes, never code.
    return '"' + ''.join('\\%03d' % byte for byte in text.encode('utf-8')) + '"'

def ask(code):
    return subprocess.check_output(['hyprctl', 'repl', 'return ' + code], text=True, timeout=5).strip()

def has_widget(monitor):
    """Whether a monitor shows a desktop widget; the layout beside it is only offered there."""
    return ask(f'tostring(require("config.widget_space").on({lua_string(monitor)}))') == 'true'

def floating_mode(name, monitor):
    """Which of the two floating layouts a workspace without tiled windows has."""
    mode = ask(f'require("config.window_actions").workspace_layout({{name={lua_string(name)}}})')
    return 'beside' if mode == 'beside' and has_widget(monitor) else 'auto'

def workspace_matcher(request):
    name = request.get('workspace')
    address = request.get('workspaceAddress')
    workspace_id = request.get('workspaceId')
    if not isinstance(name, str) or not name or name == 'special:quickshell-dock':
        raise ValueError('Espacio no válido.')
    if isinstance(address, str) and address:
        def matches(workspace):
            actual = workspace.get('address') or str(workspace.get('id', ''))
            return workspace.get('name') == name and actual == address
        return matches
    if type(workspace_id) is not int:
        raise ValueError('Espacio no válido.')
    return lambda workspace: workspace.get('name') == name and workspace.get('id') == workspace_id


def status(request):
    monitor_name = request.get('monitor')
    matches = workspace_matcher(request)
    monitor = next((m for m in query('monitors') if m['name'] == monitor_name), None)
    workspace = next((w for w in query('workspaces') if w.get('monitor') == monitor_name and matches(w)), None)
    if not monitor or not workspace:
        raise ValueError('El espacio o monitor ya no está disponible.')
    name = workspace['name']
    has_tiled = any(w.get('mapped') and w.get('floating') is False and w.get('workspace', {}).get('name') == name
                    and w.get('monitor') == monitor['id'] for w in query('clients'))
    native = workspace.get('tiledLayout', 'dwindle')
    return {'ok': True, 'mode': native if has_tiled else floating_mode(name, monitor_name), 'nativeMode': native, 'hasTiled': has_tiled,
            'monitor': monitor_name, 'workspace': name, 'workspaceId': workspace.get('id')}

def apply(request):
    if request.get("action")=="status":
        return status(request)
    mode = request.get('mode')
    if mode not in MODES:
        raise ValueError('Layout no disponible.')
    name = request.get('workspace')
    monitor_name = request.get('monitor')
    matches = workspace_matcher(request)
    monitor = next((m for m in query('monitors') if m['name'] == monitor_name), None)
    if not monitor:
        raise ValueError('El monitor ya no está disponible.')
    visible = monitor.get('specialWorkspace') or {}
    if not visible.get('name') or visible['name'] == 'special:quickshell-dock':
        visible = monitor['activeWorkspace']
    if not matches(visible):
        raise ValueError('El espacio activo cambió. Abre de nuevo el menú.')
    workspace_id = visible.get('id')
    id_check = f'w.id=={workspace_id} and ' if type(workspace_id) is int else ''
    code = (f'local m=hl.get_monitor({lua_string(monitor_name)});assert(m and m.id=={monitor["id"]},"Monitor changed");'
            f'local w=hl.get_active_special_workspace(m.name);'
            'if not w or w.name=="special:quickshell-dock" then w=hl.get_active_workspace(m.name) end;'
            f'assert(w and {id_check}w.name=={lua_string(name)} and w.monitor and w.monitor.id==m.id,"Workspace changed");'
            f'require("config.window_actions").set_layout(w,{lua_string(mode)})')
    result = subprocess.check_output(['hyprctl', 'eval', code], text=True, timeout=5).strip()
    if result != 'ok':
        raise ValueError('Hyprland no pudo cambiar el layout.')
    return {'ok': True, 'mode': mode, 'workspace': name, 'workspaceId': workspace_id, 'monitor': monitor_name}

if __name__ == '__main__':
    try:
        print(json.dumps(apply(json.loads(sys.stdin.readline())), ensure_ascii=False))
    except (ValueError, OSError, subprocess.SubprocessError, KeyError, TypeError) as error:
        print(json.dumps({'ok': False, 'error': str(error)}, ensure_ascii=False))
