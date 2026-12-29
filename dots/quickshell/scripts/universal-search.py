#!/usr/bin/env python3
"""One JSON-lines worker shared by every monitor; latest search wins."""
import argparse
import json
import os
from pathlib import Path
import queue
import sys
import threading
import time
from universal_index import FileIndex
from universal_sources import Sources
from universal_answers import Answers
from universal_dictionary import asked_word, typed_word
from universal_preview import preview
from universal_watch import FileWatcher
from universal_thumbs import Thumbnails,icon_file,wants_preview
from universal_translate import LANGUAGES,TranslationError,Translator

DEFAULTS=dict(roots=['~'],exclude=[],wallpaperRoots=['~/Pictures/wallpapers/Wallpapers'],
              bookmarkFiles=['~/Home/Scripts/my_bookmarks','~/.config/bookmenu/bookmarks'],
              configFiles=['~/.config/bookmenu/configs'],terminal='foot')
class Backend:
    def __init__(self,config,cache):
        self.config={**DEFAULTS,**config};self.cache=cache
        self.index=FileIndex(cache,self.config['roots'],self.config['exclude'])
        self.sources=Sources(self.config);self.answers=Answers();self.stop=threading.Event()
        self.output_lock=threading.Lock();self.queries=queue.Queue(maxsize=1);self.previews=queue.Queue(maxsize=1);self.online=queue.Queue(maxsize=1);self.thumb_jobs=queue.Queue(maxsize=1)
        self.thumbs=Thumbnails(cache)
        self.translations=queue.Queue(maxsize=1);self.translate_id=0
        self.translator=Translator(Path(__file__).resolve().parents[1]/'state/translator.json')
        self.watcher=FileWatcher(self.index,self.changed,self.stop);self.index.watch_directory=self.watcher.add
        self.latest=0;self.preview_id=0;self.define_id=0;self.index_thread=None;self.last_notify=0
    def emit(self,type,**data):
        with self.output_lock:
            try:print(json.dumps(dict(type=type,**data),ensure_ascii=False),flush=True)
            except (BrokenPipeError,OSError):self.stop.set()
    def status(self,force=False):
        if not force and time.monotonic()-self.last_notify<1:return
        self.last_notify=time.monotonic();self.emit('index',indexing=self.index.indexing,count=self.index.count,error=self.index.error)
    def changed(self):
        self.status(True);self.emit("changed")
    def reindex(self):
        if self.index_thread and self.index_thread.is_alive():return
        def scan():
            self.index.scan(self.stop,self.status)
            self.status(True)
            self.emit('changed')
        self.index_thread=threading.Thread(target=scan,daemon=True);self.index_thread.start()
    @staticmethod
    def replace(q,item):
        try:q.get_nowait()
        except queue.Empty:pass
        q.put_nowait(item)
    def query(self,request):
        ident=request['id'];mode=request.get('mode','all');text=str(request.get('query',''))[:1000]
        enabled=request.get('enabled',[]);items=[]
        if mode in ('all','files','folders','places','wallpaper') and 'files' in enabled:
            kind='folders' if mode in ('folders','places') else request.get('kind','')
            if mode=='wallpaper':
                for root in self.config['wallpaperRoots']:
                    items+=self.index.search(text,str(Path(root).expanduser()),'images',40)
                for item in items:item['source']='wallpaper'
            else:items+=self.index.search(text,request.get('scope',''),kind,36)
        if ident!=self.latest:return
        pending=self.decorate(items)
        items=self.sources.get(mode,text,request.get('english',False),enabled)+items
        self.emit('results',id=ident,items=items[:60]);self.status()
        if mode in ('all','web','actions') and text.strip():self.replace(self.online,request)
        if pending:self.replace(self.thumb_jobs,(ident,pending))
    def decorate(self,items):
        """Add Nirvana icons and ready previews; return files still needing one."""
        pending=[]
        for item in items:
            if item.get('source')!='file' or item.get('kind')=='images':continue
            item['iconFile']=icon_file(item['path'],item.get('kind')=='folders')
            if item.get('kind')=='folders':continue
            # File managers may already have thumbnailed any type (Office, …).
            ready=self.thumbs.cached(item['path'])
            if ready:item.update(ready)
            elif ready is None and wants_preview(item['path']):pending.append(item['path'])
        return pending
    def translate_loop(self):
        while not self.stop.is_set():
            try:r=self.translations.get(timeout=.5)
            except queue.Empty:continue
            ident=r['id']
            try:result=self.translator.translate(str(r.get('text','')),r.get('from','auto'),r.get('to','en'));error=''
            except TranslationError as caught:result=None;error=str(caught)
            except Exception as caught:result=None;error=type(caught).__name__
            # Only the latest request is shown; older ones are dropped.
            if ident==self.translate_id:self.emit('translation',id=ident,result=result,error=error,cooling=self.translator.status())
    def define(self,request):
        """Look a word up in both dictionaries at once; each answer goes out as it arrives."""
        ident=request['id'];typed=typed_word(str(request.get('text',''))[:200])
        languages,word=typed or ((),'')
        def look(language):
            result=self.answers.define(language,word)
            if ident==self.define_id:self.emit('definition',id=ident,language=language,result=result)
        for language in ('es','en'):
            if language in languages:threading.Thread(target=look,args=(language,),daemon=True).start()
            else:self.emit('definition',id=ident,language=language,result=dict(state='missing' if typed else 'invalid'))
    def thumb_loop(self):
        while not self.stop.is_set():
            try:ident,paths=self.thumb_jobs.get(timeout=.5)
            except queue.Empty:continue
            for path in paths:
                # A newer search makes the rest of this batch irrelevant.
                if ident!=self.latest or self.stop.is_set():break
                try:result=self.thumbs.make(path)
                except Exception:result={}
                if result:self.emit('thumb',path=path,**result)
    def query_loop(self):
        while not self.stop.is_set():
            try:r=self.queries.get(timeout=.5)
            except queue.Empty:continue
            try:self.query(r)
            except Exception as error:
                self.emit('results',id=r['id'],items=[],error=type(error).__name__+': '+str(error))
    def answer_loop(self):
        while not self.stop.is_set():
            try:r=self.online.get(timeout=.5)
            except queue.Empty:continue
            if r['id']!=self.latest:continue
            online='online' in r.get('enabled',[]);english=r.get('english',False)
            asked=asked_word(r.get('query','')) if online and r.get('mode','all')=='all' else None
            if asked:
                def publish(answer,ident=r['id']):
                    if ident==self.latest:self.emit('answer',id=ident,answer=answer)
                self.answers.ask(asked,english,publish);continue
            result=self.answers.answer(r.get('query',''),english,online)
            if r['id']==self.latest:self.emit('answer',id=r['id'],answer=result)
    def preview_loop(self):
        while not self.stop.is_set():
            try:r=self.previews.get(timeout=.5)
            except queue.Empty:continue
            try:result=preview(r.get('item',{}),self.cache)
            except Exception as error:result=dict(error=str(error))
            if r['id']==self.preview_id:self.emit('preview',id=r['id'],preview=result)
    def run(self):
        for target in (self.query_loop,self.preview_loop,self.answer_loop,self.thumb_loop,self.translate_loop,self.watcher.run):threading.Thread(target=target,daemon=True).start()
        self.emit('ready',languages={code:list(names) for code,names in LANGUAGES.items()});self.status(True);self.reindex()
        for line in sys.stdin:
            if len(line)>1_000_000:continue
            try:
                r=json.loads(line);action=r.get('action')
                if action=='search':
                    self.latest=int(r['id']);self.replace(self.queries,r)
                    if time.time()-self.index.last_scan>60:self.reindex()
                elif action=='preview':self.preview_id=int(r['id']);self.replace(self.previews,r)
                elif action=='reindex':self.reindex()
                elif action=='translate':self.translate_id=int(r['id']);self.replace(self.translations,r)
                elif action=='define':self.define_id=int(r['id']);self.define(r)
                elif action=='activate':
                    try:
                        for key,value in r.get('environment',{}).items():
                            if key in ('LANG','LANGUAGE') or key.startswith('LC_'):os.environ[key]=str(value)
                        self.sources.activate(r.get('item',{}),r.get('verb','open'));self.emit('activated',id=r.get('id',0))
                    except Exception as error:self.emit('actionError',error=str(error))
                elif action=='close':
                    self.latest+=1;self.preview_id+=1;self.define_id+=1
                    self.translate_id+=1
                    for q in (self.queries,self.previews,self.online,self.thumb_jobs,self.translations):
                        try:q.get_nowait()
                        except queue.Empty:pass
            except (ValueError,KeyError,TypeError):continue
        self.stop.set()

def main():
    os.umask(0o077)
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--config',default=str(Path(__file__).resolve().parents[1]/'config/universal-search.json'))
    parser.add_argument('--cache',default=str(Path(os.environ.get('XDG_CACHE_HOME',str(Path.home()/'.cache')))/'quickshell/search'))
    args=parser.parse_args()
    try:config=json.loads(Path(args.config).read_text())
    except (OSError,ValueError):config={}
    Backend(config,args.cache).run()
if __name__=='__main__':main()
