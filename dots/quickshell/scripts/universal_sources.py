"""Adapters reuse the existing local sources without copying their private data."""
import hashlib
import json
import os
from pathlib import Path
import subprocess
from urllib.parse import urlparse
from universal_index import normal

HOME=Path.home()
CONFIG=Path(os.environ.get('XDG_CONFIG_HOME',str(HOME/'.config')))
# What else finds an action, besides its title.
WORDS={'theme':'tema paleta apariencia theme palette colors appearance'}
ACTIONS=[
 ('settings','Ajustes rápidos','Quick settings','tune',['quickshell','ipc','-p',str(CONFIG/'quickshell'),'call','settings','toggle']),
 ('theme','Cambiar colores','Change colours','palette',['quickshell','ipc','-p',str(CONFIG/'quickshell'),'call','settings','open','theme']),
 ('language','Idioma de la interfaz','Interface language','translate',['quickshell','ipc','-p',str(CONFIG/'quickshell'),'call','settings','open','language']),
 ('windows','Ventanas y espacios','Windows and workspaces','desktop_windows',['quickshell','ipc','-p',str(CONFIG/'quickshell'),'call','launcher','windows']),
 ('lock','Bloquear pantalla','Lock screen','lock',['hyprlock']),
 ('clipboard','Portapapeles completo','Full clipboard history','content_paste',[str(CONFIG/'hypr/dots/.scripts/Hyprland/clipse-gui.sh')]),
 ('audio','Mezclador de audio','Audio mixer','volume_up',['pavucontrol']),
 ('network','Conexiones de red','Network connections','wifi',['nm-connection-editor']),
]
def expand(value):return Path(os.path.expandvars(str(value))).expanduser()
def matches(item,query):
    words=normal(query).split();hay=normal(item.get('title','')+' '+item.get('subtitle','')+' '+item.get('text','')+' '+(WORDS.get(item.get('id'),'') if item.get('source')=='action' else ''))
    return all(w in hay for w in words)
def read_json(path,default):
    try:return json.loads(Path(path).read_text())
    except (OSError,ValueError):return default

class Sources:
    def __init__(self,config):self.config=config
    def bookmarks(self,configs=False):
        paths=self.config.get('configFiles',['~/.config/bookmenu/configs']) if configs else self.config.get('bookmarkFiles',['~/Home/Scripts/my_bookmarks','~/.config/bookmenu/bookmarks'])
        result=[];seen=set()
        for filename in paths:
            path=expand(filename)
            try:lines=path.read_text().splitlines()
            except OSError:continue
            for line in lines:
                if not line.strip() or line.lstrip().startswith('#') or '::' not in line:continue
                title,target=(v.strip() for v in line.split('::',1))
                if not title or not target or (title,target) in seen:continue
                seen.add((title,target))
                if target.startswith(('~','/','$')):target=str(expand(target))
                result.append(dict(source='config' if configs else 'bookmark',id=hashlib.sha256((str(path)+'\0'+title+'\0'+target).encode()).hexdigest(),title=title,subtitle=target,path=target if target.startswith('/') else '',target=target,icon='settings' if configs else 'bookmark'))
        return result
    def sessions(self):
        try:
            p=subprocess.run(['herdr','session','list','--json'],capture_output=True,text=True,timeout=2)
            data=json.loads(p.stdout)
            if isinstance(data,dict):data=data.get('sessions',[])
            result=[]
            for item in data:
                ident=item if isinstance(item,str) else item.get('name') or item.get('id')
                if ident:result.append(dict(source='herdr',id=str(ident),title=str(ident),subtitle='Herdr',icon='terminal'))
            return result
        except (OSError,ValueError,subprocess.SubprocessError):return []
    def clipboard_history(self):
        config=read_json(CONFIG/'clipse/config.json',{})
        history=expand(config.get('historyFile','clipboard_history.json'))
        if not history.is_absolute():history=CONFIG/'clipse'/history
        return history
    @staticmethod
    def clip_id(item):
        # Stable across new copies (the list index shifts), unlike a position.
        raw=str(item.get('recorded',''))+'\0'+str(item.get('value','') or '')+'\0'+str(item.get('filePath','') or '')
        return hashlib.sha256(raw.encode()).hexdigest()
    def clipboard(self,pinned_only=False):
        data=read_json(self.clipboard_history(),{})
        result=[]
        for n,item in enumerate(data.get('clipboardHistory',[])[:200]):
            pinned=bool(item.get('pinned'))
            if pinned_only and not pinned:continue
            value=item.get('value','') or '';file=item.get('filePath','') or ''
            if file=='null':file=''
            if file and not expand(file).is_absolute():file=str(CONFIG/'clipse'/file)
            if file and not Path(file).is_file():file=''
            if not value and not file:continue
            if file and not Path(file).is_absolute():file=str(CONFIG/'clipse'/file)
            ident=self.clip_id(item)
            result.append(dict(source='clipboard',id=ident,pinned=pinned,title=Path(file).name if file else ' '.join(value.split())[:180],subtitle=item.get('recorded',''),icon='image' if file else 'content_paste',path=file,uri=Path(file).as_uri() if file else '',kind='images' if file else 'text',text=value))
        return result
    def toggle_pin(self,ident):
        """Flip clipse's own `pinned` flag, so clipse and clipse-gui agree.

        clipse rewrites the file on every copy; re-read right before writing
        and replace it atomically to keep that window as short as possible."""
        history=self.clipboard_history()
        data=read_json(history,None)
        entries=data.get('clipboardHistory') if isinstance(data,dict) else None
        if not isinstance(entries,list):raise ValueError('Clipboard history unavailable')
        entry=next((e for e in entries if isinstance(e,dict) and self.clip_id(e)==ident),None)
        if entry is None:raise ValueError('Clipboard entry changed')
        entry['pinned']=not bool(entry.get('pinned'))
        temp=history.with_name('.'+history.name+'.quickshell')
        with open(temp,'w',encoding='utf-8') as file:json.dump(data,file,separators=(',',':'),ensure_ascii=False)  # clipse's compact style
        os.replace(temp,history)
        return entry['pinned']
    def actions(self,english):
        return [dict(source='action',id=i,title=en if english else es,subtitle='Acción' if not english else 'Action',icon=icon) for i,es,en,icon,args in ACTIONS]
    def get(self,mode,query,english=False,enabled=()):
        result=[]
        if mode in ('all','bookmarks') and 'bookmarks' in enabled:result+=self.bookmarks()
        if mode in ('all','config') and 'config' in enabled:result+=self.bookmarks(True)
        if mode in ('all','herdr') and 'herdr' in enabled:result+=self.sessions()
        if mode in ('all','clipboard') and 'clipboard' in enabled:result+=self.clipboard()
        if mode=='pinned' and 'clipboard' in enabled:result+=self.clipboard(True)
        if mode in ('all','actions') and 'actions' in enabled:result+=self.actions(english)
        found=[r for r in result if matches(r,query)]
        if mode=='all':
            counts={};trimmed=[]
            for item in found:
                source=item['source'];counts[source]=counts.get(source,0)+1
                if counts[source]<=(5 if query.strip() else 2):trimmed.append(item)
            return trimmed
        return found[:60]
    def activate(self,item,verb='open'):
        source=item.get('source');ident=item.get('id');path=item.get('path','')
        if source=='action':
            action=next((a for a in ACTIONS if a[0]==ident),None)
            if action:return launch(action[-1])
        if source=='herdr':
            if any(i['id']==ident for i in self.sessions()):return launch([self.config.get('terminal','foot'),'--title=CodeSession','-e','herdr','session','attach',ident])
        if source=='clipboard' and verb=='pin':return self.toggle_pin(ident)
        if source=='clipboard':
            original=next((i for i in self.clipboard() if i['id']==ident),None)
            if not original:raise ValueError('Clipboard entry changed')
            if original['path'] and Path(original['path']).is_file():
                with open(original['path'],'rb') as file:subprocess.run(['wl-copy','--type','image/png'],stdin=file,check=True,timeout=3)
            else:subprocess.run(['wl-copy','--'],input=original['text'].encode(),check=True,timeout=3)
            return
        if source in ('bookmark','config'):
            original=next((i for i in self.bookmarks(source=='config') if i['id']==ident),None)
            if not original:raise ValueError('Bookmark changed')
            path=original['target']
            if verb!='reveal':
                command=self.config.get('configCommand' if source=='config' else 'bookmarkCommand',['xdg-open'])
                if not isinstance(command,list) or not command or not all(isinstance(v,str) for v in command):raise ValueError('Invalid opener command')
                return launch([*command,path])
        if source=='wallpaper':
            path=str(Path(path).resolve());roots=[expand(p).resolve() for p in self.config.get('wallpaperRoots',[])]
            if not Path(path).is_file() or not any(r in Path(path).parents for r in roots):raise ValueError('Invalid wallpaper')
            base=CONFIG/'hypr/dots/.scripts/utils/wallpaper'
            subprocess.run([str(base/'variables/set_env'),'background',path],check=True,timeout=3)
            return launch([str(base/'wallpaper')])
        if source in ('file','bookmark','config'):
            if path.startswith('/'):
                p=Path(path)
                if not p.exists():raise ValueError('File no longer exists')
                # xdg-open's generic backend may use libmagic's text/plain for
                # Markdown. GIO recognises the extension and respects its MIME
                # association instead of the unrelated plain-text default.
                return launch(['dolphin','--select',str(p)] if verb=='reveal' else ['gio','open',str(p)])
            if source=='bookmark' and urlparse(path).scheme in {'http','https','mailto','ftp'}:
                return launch(['xdg-open',path])
        raise ValueError('Unsupported result')
def launch(args):
    subprocess.Popen(args,stdin=subprocess.DEVNULL,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,start_new_session=True)
