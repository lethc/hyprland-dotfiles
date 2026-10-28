"""Quick Look assets, bounded and never executed as document code."""
import hashlib
import mimetypes
import os
from pathlib import Path
import subprocess
from universal_index import extract_text,file_kind

def preview(item,cache):
    path=Path(item.get('path',''))
    if item.get('source')=='clipboard' and not item.get('path'):
        return dict(title='Clipboard',text=item.get('text','')[:24000],kind='text')
    if not path.is_absolute() or not path.exists():return dict(error='File no longer exists')
    st=path.stat();kind=file_kind(path,path.is_dir())
    result=dict(title=path.name,path=str(path),kind=kind,size=st.st_size,mtime=st.st_mtime,mime=mimetypes.guess_type(path)[0] or '',tags='')
    if path.is_dir():
        try:result['text']='\n'.join(('▸ ' if p.is_dir() else '')+p.name for p in sorted(path.iterdir(),key=lambda p:(not p.is_dir(),p.name.lower()))[:100])
        except OSError:result['text']=''
        return result
    if kind=='images':result['image']=path.as_uri();return result
    thumb=Path(cache)/'previews';thumb.mkdir(parents=True,exist_ok=True,mode=0o700)
    key=hashlib.sha256((str(path)+str(st.st_mtime_ns)).encode()).hexdigest()
    image=thumb/(key+'.png')
    try:
        if path.suffix.lower()=='.pdf':
            if not image.exists():subprocess.run(['pdftoppm','-f','1','-singlefile','-scale-to','1000','-png',str(path),str(image.with_suffix(''))],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,timeout=5)
            if image.exists():result['image']=image.as_uri()
        elif kind=='video':
            if not image.exists():subprocess.run(['ffmpeg','-nostdin','-loglevel','error','-ss','1','-i',str(path),'-frames:v','1','-vf','scale=1000:-1','-y',str(image)],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,timeout=5)
            if image.exists():result['image']=image.as_uri()
            result['media']=path.as_uri()
        elif kind=='audio':result['media']=path.as_uri()
        else:result['text']=extract_text(path,st.st_size)[:24000]
    except (OSError,subprocess.SubprocessError):pass
    if not result.get('image') and not result.get('text') and not result.get('media'):result['text']=''
    # Generated images are disposable; bound cache growth without touching source files.
    files=list(thumb.glob('*.png'))
    if len(files)>150:
        for old in sorted(files,key=lambda p:p.stat().st_mtime)[:-120]:old.unlink(missing_ok=True)
    return result
