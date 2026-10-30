#!/usr/bin/env python3
"""Wayland window chooser for the emergency Rofi desktop (no Quickshell IPC)."""
import json
from pathlib import Path
import sys
import subprocess

def run(*args, **kwargs):
    return subprocess.check_output(args, text=True, timeout=10, **kwargs)

if __name__ == '__main__':
    try:
        windows = [w for w in json.loads(run('hyprctl','-j','clients')) if w.get('mapped') and w.get('pid',0)>0]
        labels = ['%s · %s · %s' % (w.get('class',''), w.get('title','').replace('\n',' '),w['workspace']['name']) for w in windows]
        selected = subprocess.run(['rofi','-dmenu','-i','-format','i','-p','Ventanas','-theme','spotlight-dark'],
            input='\n'.join(labels), text=True,capture_output=True)
        if selected.returncode==0 and selected.stdout.strip().isdigit():
            w=windows[int(selected.stdout.strip())]
            if w.get('workspace',{}).get('name')=='special:quickshell-dock':
                state=Path(__file__).resolve().parents[3]/'backups/desktop-recovery/legacy-minimized.json'
                records=json.loads(state.read_text()) if state.exists() else {}
                request=dict(action='restore',address=w['address'],expectedPid=w['pid'],record=records.get(w['address']))
                adapter=Path(__file__).resolve().parents[3]/'dots/quickshell/scripts/dock-window.py'
                result=subprocess.run(['python3',str(adapter)],input=json.dumps(request)+'\n',text=True,capture_output=True,timeout=10,check=True)
                if not json.loads(result.stdout).get('ok'):raise ValueError(result.stdout)
                sys.exit(0)
            selector=json.dumps('address:'+w['address']);stable=int(w['stableId'],16)
            code=f'local w=hl.get_window({selector});if w and w.pid=={w["pid"]} and tonumber(w.stable_id,16)=={stable} then hl.dispatch(hl.dsp.focus({{window={selector}}}));if w.floating then hl.dispatch(hl.dsp.window.alter_zorder({{window={selector},mode="top"}})) end end'
            run('hyprctl','eval',code)
    except (OSError,ValueError,KeyError,IndexError,subprocess.SubprocessError) as error:
        print(error)
