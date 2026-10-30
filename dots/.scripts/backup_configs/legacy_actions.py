#!/usr/bin/env python3
"""Alternative interfaces for current shortcuts; never invokes Quickshell IPC."""
import json
import os
from pathlib import Path
import subprocess
import sys

HERE=Path(__file__).resolve().parent
REPO=HERE.parents[2]
CONFIG=Path(os.environ.get('XDG_CONFIG_HOME',str(Path.home()/'.config')))

def select(lines, prompt):
    result=subprocess.run(['rofi','-dmenu','-i','-format','i','-p',prompt,'-theme','spotlight-dark'],input='\n'.join(lines),text=True,capture_output=True)
    if result.returncode or not result.stdout.strip().isdigit():return None
    index=int(result.stdout.strip())
    return index if index<len(lines) else None

def dispatch(args):
    key=tuple(args)
    scripts=REPO/'dots/.scripts/rofi'
    if key in [('launcher','toggle'),('launcher','launchpad'),('search','open','apps')]:return ['rofi','-show','drun','-theme','spotlight-dark']
    if key==('launcher','windows'):return ['python3',str(HERE/'window_picker.py')]
    if key==('search','open','clipboard'):return [str(REPO/'dots/.scripts/Hyprland/clipse-gui.sh')]
    modes={'web':['websearch'],'herdr':['herdr_session'],'places':['placesmenu','open_with_filemager'],'wallpaper':['wallpaper_picker']}
    if len(args)==3 and args[:2]==['search','open'] and args[2] in modes:
        name,*rest=modes[args[2]];return ['bash',str(scripts/name),*rest]
    if key in [('search','open','bookmarks'),('search','open','config')]:
        cfg=key[-1]=='config'
        path=CONFIG/'bookmenu/configs' if cfg else Path.home()/'Home/Scripts/my_bookmarks'
        return ['bash',str(scripts/'bookmenu'),'-p','Configuraciones' if cfg else 'Marcadores','-b',str(path),'-co','kitty --title=MyConfigs -e nvim' if cfg else 'xdg-open']
    if key==('settings','toggle'):return ['swaync-client','-t']
    if key==('controls','finishEditing'):return []
    if key==('power','toggle'):
        index=select(['Cerrar sesión','Reiniciar','Apagar'],'Sesión')
        if index is None or select(['Cancelar','Confirmar'],'¿Confirmar?')!=1:return []
        return [['hyprctl','eval','hl.dispatch(hl.dsp.exit())'],['systemctl','reboot'],['systemctl','poweroff']][index]
    if key==('shortcuts','toggle'):
        binds=json.loads(subprocess.check_output(['hyprctl','-j','binds'],text=True,timeout=5))
        select([f'{b.get("modmask",0)} + {b.get("key","")}  {b.get("description","")}' for b in binds],'Atajos actuales')
        return []
    if key==('dock','minimizeActive'):
        client=json.loads(subprocess.check_output(['hyprctl','-j','activewindow'],text=True,timeout=5))
        if not client.get('address'):return []
        request=dict(action='minimize',address=client['address'],expectedPid=client['pid'])
        result=subprocess.run(['python3',str(REPO/'dots/quickshell/scripts/dock-window.py')],input=json.dumps(request)+'\n',text=True,capture_output=True,timeout=10,check=True)
        result=json.loads(result.stdout)
        if not result.get('ok'):raise ValueError(str(result))
        if result.get('record'):
            path=REPO/'backups/desktop-recovery/legacy-minimized.json';path.parent.mkdir(parents=True,exist_ok=True,mode=0o700)
            records=json.loads(path.read_text()) if path.exists() else {}
            records[client['address']]=result['record']
            temporary=path.with_suffix('.tmp');temporary.write_text(json.dumps(records));temporary.replace(path)
        return []
    raise ValueError('Acción sin alternativa: '+' '.join(args))

if __name__=='__main__':
    try:
        command=dispatch(sys.argv[1:])
        if command:os.execvp(command[0],command)
    except (OSError,ValueError,KeyError,subprocess.SubprocessError) as error:
        sys.exit(str(error))
