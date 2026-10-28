"""Private incremental file index; queries and clipboard contents are never stored."""
import os
from contextlib import contextmanager
from pathlib import Path
import re
import shlex
import sqlite3
import subprocess
import time
import unicodedata
import zipfile
import xml.etree.ElementTree as ET
SKIP={'.git','node_modules','__pycache__','vendor','target','build','dist','venv','env','.venv','Trash','lost+found'}
TEXT=set('txt md markdown rst org csv tsv json yaml yml toml ini conf cfg lua py js ts qml html css sh bash zsh fish c h cpp rs go java tex srt vtt ics'.split())
KINDS={'images':set('png jpg jpeg webp gif bmp avif heic tif tiff svg'.split()),'video':set('mp4 mkv mov webm avi m4v'.split()),'audio':set('mp3 flac ogg opus wav m4a aac'.split()),'documents':set('pdf doc docx odt rtf txt md org rst tex epub'.split()),'presentations':set('ppt pptx odp key'.split()),'spreadsheets':set('xls xlsx ods csv tsv'.split()),'archives':set('zip tar gz xz bz2 zst rar 7z'.split())}
ALIASES={'imagen':'images','image':'images','imagenes':'images','foto':'images','photos':'images','videos':'video','musica':'audio','music':'audio','document':'documents','documentos':'documents','documento':'documents','carpeta':'folders','carpetas':'folders','folder':'folders','presentaciones':'presentations','hojas':'spreadsheets','archivo':'files','archivos':'files'}
def normal(value):
    return ''.join(c for c in unicodedata.normalize('NFD',str(value).casefold()) if not unicodedata.combining(c))
def file_kind(path,directory=False):
    if directory:return 'folders'
    ext=path.suffix.lower().lstrip('.')
    return next((kind for kind,exts in KINDS.items() if ext in exts),'files')
def tags_for(path):
    try:return ','.join(t.strip() for t in re.split('[,;]',os.getxattr(path,'user.xdg.tags').decode('utf-8','replace')) if t.strip())[:2048]
    except OSError:return ''
def extract_text(path,size):
    ext=path.suffix.lower().lstrip('.')
    try:
        if ext in TEXT and size<=2_000_000:
            raw=path.read_bytes()[:262144]
            return '' if b'\0' in raw else raw.decode('utf-8','replace')
        if ext=='pdf' and size<=15_000_000:
            p=subprocess.run(['pdftotext','-f','1','-l','12',str(path),'-'],capture_output=True,timeout=3)
            return p.stdout[:262144].decode('utf-8','replace')
        if ext in {'docx','odt','pptx','xlsx','ods','odp'} and size<=15_000_000:
            with zipfile.ZipFile(path) as z:
                names=[n for n in z.namelist() if n in {'word/document.xml','content.xml','xl/sharedStrings.xml'} or re.fullmatch(r'ppt/slides/slide\d+\.xml',n)][:24]
                out=[]
                for name in names:
                    if z.getinfo(name).file_size<=1_000_000:out.append(' '.join(ET.fromstring(z.read(name)).itertext()))
                return '\n'.join(out)[:262144]
    except (OSError,subprocess.SubprocessError,zipfile.BadZipFile,ET.ParseError,KeyError):pass
    return ''
def parse_query(query):
    try:parts=shlex.split(query)
    except ValueError:parts=query.split()
    result={'words':[],'ext':'','kind':'','tag':'','folders':False}
    for part in parts:
        key,sep,value=part.partition(':');key=normal(key)
        if sep and key in {'ext','extension','tipo','type','kind','tag','etiqueta'}:
            if key in {'ext','extension'}:result['ext']=value.lstrip('.').lower()
            elif key in {'tag','etiqueta'}:result['tag']=normal(value)
            else:
                value=ALIASES.get(normal(value),normal(value))
                if value in set().union(*KINDS.values()):result['ext']=value
                else:result['kind']=value
        elif part.startswith('#') and len(part)>1:result['tag']=normal(part[1:])
        elif re.fullmatch(r'\.[a-zA-Z0-9]{1,10}',part):result['ext']=part[1:].lower()
        else:result['words'].append(normal(part))
    if query.startswith('/') and not query.startswith('//'):
        result['folders']=True;result['words']=[normal(query[1:].strip())] if query[1:].strip() else []
    return result
def escaped_like(value):return value.replace('\\','\\\\').replace('%','\\%').replace('_','\\_')
class FileIndex:
    def __init__(self,cache,roots,exclude=()):
        self.cache=Path(cache);self.cache.mkdir(parents=True,exist_ok=True,mode=0o700);self.db=self.cache/'files.sqlite3'
        self.roots=[Path(r).expanduser().resolve() for r in roots];self.exclude=[Path(p).expanduser().resolve() for p in exclude]
        self.indexing=False;self.count=0;self.last_scan=0;self.error='';self.watch_directory=None
        with self.connect() as db:
            db.executescript('''CREATE TABLE IF NOT EXISTS files(path TEXT PRIMARY KEY,name TEXT,namefold TEXT,parent TEXT,ext TEXT,kind TEXT,size INTEGER,mtime INTEGER,tags TEXT,tagfold TEXT,generation INTEGER,indexed INTEGER DEFAULT 0);
                CREATE INDEX IF NOT EXISTS files_modified ON files(mtime DESC);
                CREATE VIRTUAL TABLE IF NOT EXISTS content USING fts5(path UNINDEXED,body,tokenize='unicode61 remove_diacritics 2');''')
            self.count=db.execute('SELECT count(*) FROM files').fetchone()[0]
    @contextmanager
    def connect(self):
        db=sqlite3.connect(self.db,timeout=20)
        try:
            db.execute('PRAGMA journal_mode=WAL');db.row_factory=sqlite3.Row
            with db:yield db
        finally:db.close()
    def allowed(self,path):return not any(path==p or p in path.parents for p in self.exclude)
    def scan(self,stop=None,notify=None):
        if self.indexing:return
        self.indexing=True;self.error='';generation=time.time_ns();visited=0
        try:
            with self.connect() as db:
                for root in self.roots:
                    if not root.is_dir() or not self.allowed(root):continue
                    stack=[root]
                    while stack:
                        if stop and stop.is_set():return
                        directory=stack.pop()
                        if self.watch_directory:self.watch_directory(directory)
                        try:entries=sorted(os.scandir(directory),key=lambda e:e.name)
                        except OSError:continue
                        for entry in entries:
                            if entry.name.startswith('.') or entry.name in SKIP or entry.is_symlink():continue
                            path=Path(entry.path)
                            if not self.allowed(path):continue
                            try:
                                isdir=entry.is_dir(follow_symlinks=False)
                                if not isdir and not entry.is_file(follow_symlinks=False):continue
                                st=entry.stat(follow_symlinks=False)
                                if isdir:stack.append(path)
                                old=db.execute('SELECT mtime,size,tags FROM files WHERE path=?',(str(path),)).fetchone();tags=tags_for(path)
                                changed=not old or old['mtime']!=st.st_mtime_ns or old['size']!=st.st_size or old['tags']!=tags
                                if changed:
                                    db.execute('INSERT OR REPLACE INTO files VALUES(?,?,?,?,?,?,?,?,?,?,?,0)',(str(path),path.name,normal(path.name),str(path.parent),path.suffix.lower().lstrip('.'),file_kind(path,isdir),st.st_size,st.st_mtime_ns,tags,normal(tags),generation))
                                    db.execute('DELETE FROM content WHERE path=?',(str(path),))
                                else:db.execute('UPDATE files SET generation=? WHERE path=?',(generation,str(path)))
                                visited+=1
                                if visited%400==0:
                                    db.commit();self.count=visited
                                    if notify:notify()
                                    time.sleep(.015)
                            except OSError:continue
                    db.commit()
                for row in db.execute('SELECT path FROM files WHERE generation<?',(generation,)).fetchall():
                    db.execute('DELETE FROM files WHERE path=?',(row['path'],));db.execute('DELETE FROM content WHERE path=?',(row['path'],))
                db.commit();self.count=db.execute('SELECT count(*) FROM files').fetchone()[0]
                if notify:notify()
                for n,row in enumerate(db.execute("SELECT path,size FROM files WHERE indexed=0 AND kind!='folders'").fetchall()):
                    if stop and stop.is_set():return
                    body=extract_text(Path(row['path']),row['size'])
                    if db.execute('SELECT 1 FROM files WHERE path=?',(row['path'],)).fetchone():
                        db.execute('DELETE FROM content WHERE path=?',(row['path'],))
                        if body:db.execute('INSERT INTO content(path,body) VALUES(?,?)',(row['path'],body))
                    db.execute('UPDATE files SET indexed=1 WHERE path=?',(row['path'],))
                    if n%10==0 or Path(row['path']).suffix.lower()=='.pdf':db.commit();time.sleep(.02)
                db.commit();self.last_scan=time.time()
        except (OSError,sqlite3.Error) as error:self.error=str(error)
        finally:
            self.indexing=False
            if notify:notify()
    def update_paths(self,paths,watch=None):
        with self.connect() as db:
            stack=list(paths)
            while stack:
                path=stack.pop()
                if not self.allowed(path):continue
                if path.is_symlink() or not path.exists():
                    old=[r['path'] for r in db.execute("SELECT path FROM files WHERE path=? OR path LIKE ? ESCAPE '\\'",(str(path),escaped_like(str(path)+'/')+'%'))]
                    for name in old:
                        db.execute('DELETE FROM files WHERE path=?',(name,));db.execute('DELETE FROM content WHERE path=?',(name,))
                    continue
                if not path.is_file() and not path.is_dir():continue
                isdir=path.is_dir();st=path.stat();tags=tags_for(path)
                old=db.execute('SELECT mtime,size,tags FROM files WHERE path=?',(str(path),)).fetchone()
                if isdir:
                    if watch:watch(path)
                    # Only descend newly discovered directories; existing folder
                    # metadata changes must not scan their whole tree again.
                    if not old:
                        try:stack.extend(p for p in path.iterdir() if not p.name.startswith('.') and p.name not in SKIP)
                        except OSError:pass
                if old and old['mtime']==st.st_mtime_ns and old['size']==st.st_size and old['tags']==tags:continue
                generation=time.time_ns()
                db.execute('INSERT OR REPLACE INTO files VALUES(?,?,?,?,?,?,?,?,?,?,?,1)',(str(path),path.name,normal(path.name),str(path.parent),path.suffix.lower().lstrip('.'),file_kind(path,isdir),st.st_size,st.st_mtime_ns,tags,normal(tags),generation))
                db.execute('DELETE FROM content WHERE path=?',(str(path),))
                body='' if isdir else extract_text(path,st.st_size)
                if body:db.execute('INSERT INTO content(path,body) VALUES(?,?)',(str(path),body))
            self.count=db.execute('SELECT count(*) FROM files').fetchone()[0]
    def search(self,query,scope='',kind='',limit=36):
        parsed=parse_query(query);kind=parsed['kind'] or kind;clauses=[];params=[]
        for excluded in self.exclude:
            clauses.append("path!=? AND path NOT LIKE ? ESCAPE '\\'")
            params.extend([str(excluded),escaped_like(str(excluded).rstrip('/')+'/')+'%'])
        if self.roots:
            clauses.append('('+' OR '.join("path LIKE ? ESCAPE '\\'" for root in self.roots)+')')
            params.extend(escaped_like(str(root).rstrip('/')+'/')+'%' for root in self.roots)
        if scope:
            folder=Path(scope).expanduser().resolve();clauses.append("path LIKE ? ESCAPE '\\'");params.append(escaped_like(str(folder).rstrip('/')+'/')+'%')
        if parsed['ext']:clauses.append('ext=?');params.append(parsed['ext'])
        if parsed['tag']:clauses.append("(','||tagfold||',') LIKE ? ESCAPE '\\'");params.append('%,'+escaped_like(parsed['tag'])+',%')
        if parsed['folders']:kind='folders'
        if kind and kind!='files':clauses.append('kind=?');params.append(kind)
        base=' AND '.join(clauses) or '1';words=parsed['words'];name_clauses=[];name_params=[]
        for word in words:
            name_clauses.append("(namefold LIKE ? ESCAPE '\\' OR lower(parent) LIKE ? ESCAPE '\\')");val='%'+escaped_like(word)+'%';name_params.extend([val,val])
        sql='SELECT * FROM files WHERE '+base+(' AND '+' AND '.join(name_clauses) if name_clauses else '')
        sql+=' ORDER BY '+("CASE WHEN namefold LIKE ? ESCAPE '\\' THEN 0 ELSE 1 END," if words else '')+'mtime DESC LIMIT ?'
        args=params+name_params+([escaped_like(' '.join(words))+'%'] if words else [])+[limit]
        with self.connect() as db:
            rows=list(db.execute(sql,args));tokens=re.findall(r'\w+',' '.join(words))
            if tokens and len(rows)<limit and kind!='folders':
                expr=' AND '.join('"'+t.replace('"','""')+'"*' for t in tokens[:12])
                more=db.execute('SELECT files.* FROM content JOIN files USING(path) WHERE content MATCH ? AND '+base+' ORDER BY rank LIMIT ?',[expr,*params,limit]).fetchall()
                known={r['path'] for r in rows};rows.extend(r for r in more if r['path'] not in known)
            return [self.item(r) for r in rows[:limit] if Path(r['path']).exists()]
    @staticmethod
    def item(row):
        return dict(source='file',id=row['path'],title=row['name'],subtitle=row['parent'],path=row['path'],uri=Path(row['path']).as_uri(),kind=row['kind'],ext=row['ext'],size=row['size'],mtime=row['mtime']/1e9,tags=row['tags'],icon={'folders':'folder','images':'image','video':'movie','audio':'music_note'}.get(row['kind'],'description'))
