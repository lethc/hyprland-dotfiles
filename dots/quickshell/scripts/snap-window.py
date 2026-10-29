"""Place explicit windows into snap zones, validating identities and scope."""
import json
from pathlib import Path
import subprocess
import sys
import re
import math
import time


def query(name):
    return json.loads(subprocess.check_output(['hyprctl','-j',name],text=True,timeout=5))


def single_snap(request):
    address=request.get('address','')
    if not re.fullmatch(r'0x[0-9a-fA-F]+',address):
        raise ValueError('Dirección de ventana inválida.')
    layouts=json.loads((Path(__file__).resolve().parents[1]/'assets/SnapLayouts.json').read_text())['layouts']
    index,zone=request.get('layout'),request.get('zone')
    if type(index) is not int or not 0 <= index < len(layouts) or type(zone) is not int or not 0 <= zone < len(layouts[index]['zones']):
        raise ValueError('Zona de distribución inválida.')
    window=next((w for w in query('clients') if w['address'].lower()==address.lower()),None)
    monitor=next((m for m in query('monitors') if m['name']==request.get('monitor')),None)
    if not window or not monitor or not window.get('mapped') or window.get('hidden') or window['workspace']['name']=='special:quickshell-dock':
        raise ValueError('La ventana o el monitor ya no están disponibles.')
    if type(request.get('expectedPid')) is not int or window['pid']!=request['expectedPid'] or int(window['stableId'],16)!=request.get('stableId'):
        raise ValueError('La ventana cambió durante el arrastre.')
    x,y,w,h=layouts[index]['zones'][zone]
    selector=json.dumps('address:'+address)
    name=json.dumps(monitor['name'])
    workspace=json.dumps(window['workspace']['name'])
    code=(f'local w=hl.get_window({selector}); local m=hl.get_monitor({name}); '
          f'if w and m and w.mapped and w.pid=={window["pid"]} and (w.stable_id=={request["stableId"]} or (type(w.stable_id)=="string" and tonumber(w.stable_id,16)=={request["stableId"]})) '
          f'and w.monitor and w.monitor.id=={window["monitor"]} and w.workspace and w.workspace.name=={workspace} then '
          f'if w.monitor.id~=m.id then hl.dispatch(hl.dsp.window.move({{window={selector},monitor={name},follow=false}}));hl.exec_scheduled_prop_refresh_immediately() end; '
          f'require("config.window_geometry").snap(w,m,{x},{y},{w},{h});hl.dispatch(hl.dsp.focus({{window={selector}}})) end')
    result=subprocess.check_output(['hyprctl','eval',code],text=True,timeout=5).strip()
    if result!='ok':
        raise RuntimeError(result)
    return {'ok':True}


def identity(window):
    return {'address': window['address'], 'expectedPid': window['pid'], 'stableId': int(window['stableId'], 16)}


def matches_identity(window, snapshot):
    return (window and type(snapshot.get('expectedPid')) is int and type(snapshot.get('stableId')) is int
            and window['pid'] == snapshot['expectedPid'] and int(window['stableId'], 16) == snapshot['stableId'])


def eligible(window, monitor, workspace):
    return (window.get('mapped') and not window.get('hidden') and not window.get('pinned')
            and window.get('acceptsInput', True) and window.get('workspace', {}).get('name') == workspace
            and workspace != 'special:quickshell-dock' and window.get('monitor') == monitor['id'])


def inspect(request):
    layouts=json.loads((Path(__file__).resolve().parents[1]/'assets/SnapLayouts.json').read_text())['layouts']
    index,zone=request.get('layout'),request.get('zone')
    if type(index) is not int or not 0 <= index < len(layouts) or type(zone) is not int or not 0 <= zone < len(layouts[index]['zones']):
        raise ValueError('Diseño inválido.')
    clients=query('clients')
    anchor=next((w for w in clients if w['address']==request.get('address')),None)
    monitor=next((m for m in query('monitors') if m['name']==request.get('monitor')),None)
    if not monitor or not matches_identity(anchor,request):
        raise ValueError('La ventana colocada ya no está disponible.')
    workspace=anchor['workspace']['name']
    if not eligible(anchor,monitor,workspace):
        return {'ok':True,'context':None}
    rect=layouts[index]['zones'][zone]
    if rect == [0,0,1,1]:
        return {'ok':True,'context':None}
    candidates=[w for w in clients if w['address'] != anchor['address'] and eligible(w,monitor,workspace)]
    candidates.sort(key=lambda w: w.get('focusHistoryID',-1) if w.get('focusHistoryID',-1)>=0 else 1000000)
    if not candidates:
        return {'ok':True,'context':None}
    return {'ok':True,'context':{
        'monitor':monitor['name'],'monitorId':monitor['id'],'workspace':workspace,
        'anchor':dict(identity(anchor),at=anchor['at'],size=anchor['size'],title=anchor.get('title',''),appId=anchor.get('class','')),
        'anchorRect':rect,'baseZones':layouts[index]['zones'],
        'candidates':[dict(identity(w),title=w.get('title',''),appId=w.get('class','')) for w in candidates]}}


def rectangle(value):
    if not isinstance(value,list) or len(value)!=4 or any(type(v) not in (int,float) or not math.isfinite(v) for v in value):
        raise ValueError('Zona inválida.')
    x,y,w,h=value
    if x<0 or y<0 or w<=0 or h<=0 or x+w>1.000001 or y+h>1.000001:
        raise ValueError('La zona sale del área útil del monitor.')
    return value


def overlaps(a,b):
    return a[0]<b[0]+b[2]-0.00001 and a[0]+a[2]>b[0]+0.00001 and a[1]<b[1]+b[3]-0.00001 and a[1]+a[3]>b[1]+0.00001


def geometry_matches(window, snapshot):
    return all(isinstance(snapshot.get(field), list) and len(snapshot[field]) == 2
               and all(type(v) in (int, float) and math.isfinite(v) for v in snapshot[field])
               and all(abs(a-b) <= 2 for a,b in zip(window[field], snapshot[field])) for field in ('at','size'))


def complete(request):
    context=request.get('context')
    placements=request.get('placements')
    if not isinstance(context,dict) or not isinstance(placements,list) or not placements or len(placements)>100:
        raise ValueError('Faltan las ventanas que quieres distribuir.')
    monitor=next((m for m in query('monitors') if m['name']==context.get('monitor')),None)
    if not monitor or monitor['id']!=context.get('monitorId'):
        raise ValueError('El monitor cambió; vuelve a elegir el diseño.')
    clients={w['address']:w for w in query('clients')}
    anchor_snapshot=context.get('anchor',{})
    anchor=clients.get(anchor_snapshot.get('address'))
    workspace=context.get('workspace')
    if not matches_identity(anchor,anchor_snapshot) or not eligible(anchor,monitor,workspace):
        raise ValueError('La ventana colocada cambió de espacio o se cerró.')
    if not geometry_matches(anchor, anchor_snapshot):
        raise ValueError('La ventana colocada cambió de tamaño o posición; vuelve a elegir el diseño.')
    rects=[rectangle(context.get('anchorRect'))]
    seen={anchor['address']}
    chosen=[]
    fixed=context.get('fixed',[])
    if not isinstance(fixed,list) or len(fixed)>100:
        raise ValueError('Ventanas colocadas inválidas.')
    fixed_windows=[]
    for item in fixed:
        if not isinstance(item,dict):raise ValueError('Ventana colocada inválida.')
        window=clients.get(item.get('address'))
        if not matches_identity(window,item) or not eligible(window,monitor,workspace) or window['address'] in seen or not geometry_matches(window,item):
            raise ValueError('Una ventana ya colocada cambió; vuelve a elegir el diseño.')
        rect=rectangle(item.get('rect'))
        if any(overlaps(rect,other) for other in rects):
            raise ValueError('Las zonas colocadas se superponen.')
        rects.append(rect);seen.add(window['address']);fixed_windows.append(window)
    for item in placements:
        if not isinstance(item,dict):raise ValueError('Ventana inválida.')
        window=clients.get(item.get('address'))
        if not matches_identity(window,item) or not eligible(window,monitor,workspace) or window['address'] in seen:
            raise ValueError('Una ventana cambió de espacio, está duplicada o se cerró. No se aplicó el reparto.')
        rect=rectangle(item.get('rect'))
        if any(overlaps(rect,other) for other in rects):
            raise ValueError('Las zonas se superponen; no se aplicó el reparto.')
        rects.append(rect);seen.add(window['address']);chosen.append((window,rect))
    # Validate every participant in the same Lua transaction before moving any.
    code=['local m=hl.get_monitor('+json.dumps(monitor['name'])+'); assert(m and m.id=='+str(monitor['id'])+',"El monitor cambió"); local targets={};']
    def guard(window,variable):
        selector=json.dumps('address:'+window['address'])
        code.append('local '+variable+'=hl.get_window('+selector+'); assert('+variable+' and '+variable+'.mapped and not '+variable+'.hidden and not '+variable+'.pinned and '+variable+'.pid=='+str(window['pid'])+' and ('+variable+'.stable_id=='+str(int(window['stableId'],16))+' or (type('+variable+'.stable_id)=="string" and tonumber('+variable+'.stable_id,16)=='+str(int(window['stableId'],16))+')) and '+variable+'.monitor and '+variable+'.monitor.id==m.id and '+variable+'.workspace and '+variable+'.workspace.name=='+json.dumps(workspace)+',"Una ventana cambió antes de aplicar el reparto");')
    def guard_geometry(window,variable):
        code.append('assert(math.abs('+variable+'.at.x-'+str(window['at'][0])+')<=2 and math.abs('+variable+'.at.y-'+str(window['at'][1])+')<=2 and math.abs('+variable+'.size.x-'+str(window['size'][0])+')<=2 and math.abs('+variable+'.size.y-'+str(window['size'][1])+')<=2,"Una ventana colocada se movió");')
    guard(anchor,'anchor');guard_geometry(anchor,'anchor')
    for i,window in enumerate(fixed_windows):
        variable='fixed'+str(i);guard(window,variable);guard_geometry(window,variable)
    for i,(window,rect) in enumerate(chosen):
        variable='w'+str(i);guard(window,variable);code.append('targets['+str(i+1)+']='+variable+';')
    for i,(window,rect) in enumerate(chosen):
        code.append('require("config.window_geometry").snap(targets['+str(i+1)+'],m,'+','.join(str(v) for v in rect)+');')
    code.append('hl.dispatch(hl.dsp.focus({window='+json.dumps('address:'+chosen[-1][0]['address'])+'}));')
    result=subprocess.check_output(['hyprctl','eval',' '.join(code)],text=True,timeout=5).strip()
    if result!='ok':raise RuntimeError(result)
    # Geometry can settle after GTK constraints are refreshed. Keep a snapshot of
    # each filled zone so a later click never rearranges windows already placed.
    time.sleep(0.22)
    current={w['address']:w for w in query('clients')}
    filled=list(fixed)
    for window,rect in chosen:
        now=current.get(window['address'])
        if not matches_identity(now,identity(window)) or not eligible(now,monitor,workspace):
            raise ValueError('La ventana cambió después de colocarla.')
        filled.append(dict(identity(now),at=now['at'],size=now['size'],rect=rect))
    remaining=[w for w in context.get('candidates',[]) if w['address'] not in seen
               and matches_identity(current.get(w['address']),w) and eligible(current[w['address']],monitor,workspace)]
    return {'ok':True,'placed':len(chosen),'context':dict(context,fixed=filled,candidates=remaining)}


def native_maximize(request):
    target=request.get('address','')
    if not isinstance(target,str) or not re.fullmatch(r'0x[0-9a-fA-F]+',target):
        raise ValueError('Dirección de ventana inválida.')
    window=next((w for w in query('clients') if w['address'].lower()==target.lower()),None)
    if not matches_identity(window,request) or not window.get('mapped') or window.get('hidden') or window.get('workspace',{}).get('name')=='special:quickshell-dock':
        raise ValueError('La ventana cambió o ya no está disponible.')
    selected=json.dumps('address:'+target.lower())
    workspace=json.dumps(window['workspace']['name'])
    # This compositor can advertise MAXIMIZED to suppress client decorations
    # while the real floating frame is still small. A restore-button request
    # must toggle the real Complete zone, rather than silently doing nothing.
    wanted=',true' if request['action']=='maximize' else ''
    code=(f'local w=hl.get_window({selected}); '
          f'if w and w.mapped and w.pid=={request["expectedPid"]} and (w.stable_id=={request["stableId"]} or (type(w.stable_id)=="string" and tonumber(w.stable_id,16)=={request["stableId"]})) '
          f'and w.monitor and w.monitor.id=={window["monitor"]} and w.workspace and w.workspace.name=={workspace} then '
          f'require("config.window_geometry").maximize(w{wanted}) end')
    result=subprocess.check_output(['hyprctl','eval',code],text=True,timeout=5).strip()
    if result!='ok':raise RuntimeError(result)
    return {'ok':True}


def apply(request):
    action=request.get('action','snap')
    if action in ('maximize','unmaximize','toggle-maximize'):return native_maximize(request)
    if action=='snap':return single_snap(request)
    if action=='inspect':return inspect(request)
    if action=='assist':return complete(request)
    raise ValueError('Acción desconocida.')


if __name__=='__main__':
    try:
        request=json.loads(sys.stdin.readline())
        if not isinstance(request,dict):raise ValueError('Solicitud inválida.')
        result=apply(request)
    except Exception as error:
        result={'ok':False,'error':str(error)}
    print(json.dumps(result))
