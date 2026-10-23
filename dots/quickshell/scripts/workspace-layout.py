"""Choose a workspace layout, guarding the active workspace on its output."""
import json
import subprocess
import sys

MODES = ('auto', 'dwindle', 'scrolling', 'master', 'monocle')

def query(name):
    return json.loads(subprocess.check_output(['hyprctl', '-j', name], text=True, timeout=5))

def lua_string(text):
    # Encode arbitrary workspace names as UTF-8 Lua byte escapes, never code.
    return '"' + ''.join('\\%03d' % byte for byte in text.encode('utf-8')) + '"'

def status(request):
    monitor_name=request.get('monitor')
    name=request.get('workspace')
    expected=request.get('workspaceId')
    if type(expected) is not int or not isinstance(name,str):
        raise ValueError('Espacio no válido.')
    monitor=next((m for m in query('monitors') if m['name']==monitor_name),None)
    workspace=next((w for w in query('workspaces') if w['name']==name and w['id']==expected and w.get('monitor')==monitor_name),None)
    if not monitor or not workspace or name=='special:quickshell-dock':
        raise ValueError('El espacio o monitor ya no está disponible.')
    has_tiled=any(w.get('mapped') and w.get('floating') is False and w.get('workspace',{}).get('name')==name
                  and w.get('monitor')==monitor['id'] for w in query('clients'))
    native=workspace.get('tiledLayout','dwindle')
    return {'ok':True,'mode':native if has_tiled else 'auto','nativeMode':native,'hasTiled':has_tiled,
            'monitor':monitor_name,'workspace':name,'workspaceId':expected}

def apply(request):
    if request.get("action")=="status":
        return status(request)
    mode = request.get('mode')
    if mode not in MODES:
        raise ValueError('Layout no disponible.')
    name = request.get('workspace')
    monitor_name = request.get('monitor')
    expected = request.get('workspaceId')
    if not isinstance(name, str) or not name or name == 'special:quickshell-dock' or type(expected) is not int:
        raise ValueError('Espacio no válido.')
    monitor = next((m for m in query('monitors') if m['name'] == monitor_name), None)
    if not monitor:
        raise ValueError('El monitor ya no está disponible.')
    visible = monitor.get('specialWorkspace') or {}
    if not visible.get('name') or visible['name'] == 'special:quickshell-dock':
        visible = monitor['activeWorkspace']
    if visible['name'] != name or visible['id'] != expected:
        raise ValueError('El espacio activo cambió. Abre de nuevo el menú.')
    code = (f'local m=hl.get_monitor({lua_string(monitor_name)});assert(m and m.id=={monitor["id"]},"Monitor changed");'
            f'local w=hl.get_active_special_workspace(m.name);'
            'if not w or w.name=="special:quickshell-dock" then w=hl.get_active_workspace(m.name) end;'
            f'assert(w and w.id=={expected} and w.name=={lua_string(name)} and w.monitor and w.monitor.id==m.id,"Workspace changed");'
            f'require("config.window_actions").set_layout(w,{lua_string(mode)})')
    result = subprocess.check_output(['hyprctl', 'eval', code], text=True, timeout=5).strip()
    if result != 'ok':
        raise ValueError('Hyprland no pudo cambiar el layout.')
    return {'ok': True, 'mode': mode, 'workspace': name, 'workspaceId': expected, 'monitor': monitor_name}

if __name__ == '__main__':
    try:
        print(json.dumps(apply(json.loads(sys.stdin.readline())), ensure_ascii=False))
    except (ValueError, OSError, subprocess.SubprocessError, KeyError, TypeError) as error:
        print(json.dumps({'ok': False, 'error': str(error)}, ensure_ascii=False))
