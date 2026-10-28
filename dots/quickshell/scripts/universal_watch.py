"""Linux inotify updates the private index while files change; polling is fallback."""
import ctypes
import os
from pathlib import Path
import select
import struct
import threading
import time
from universal_index import SKIP

class FileWatcher:
    def __init__(self,index,notify,stop):
        self.index=index;self.notify=notify;self.stop=stop;self.paths={};self.lock=threading.Lock()
        self.lib=ctypes.CDLL(None,use_errno=True)
        self.fd=self.lib.inotify_init1(os.O_NONBLOCK|os.O_CLOEXEC)
        self.mask=0x00000008|0x00000004|0x00000040|0x00000080|0x00000100|0x00000200|0x00000400
    def add(self,path):
        if self.fd<0:return
        with self.lock:
            wd=self.lib.inotify_add_watch(self.fd,os.fsencode(path),self.mask)
            if wd>=0:self.paths[wd]=Path(path)
    def run(self):
        if self.fd<0:return
        pending=set();changed=0
        try:
            while not self.stop.is_set():
                if select.select([self.fd],[],[],.3)[0]:
                    raw=os.read(self.fd,262144);pos=0
                    while pos+16<=len(raw):
                        wd,mask,cookie,length=struct.unpack_from('iIII',raw,pos)
                        name=os.fsdecode(raw[pos+16:pos+16+length].split(b'\0',1)[0]);pos+=16+length
                        with self.lock:directory=self.paths.get(wd)
                        if mask&0x00004000:
                            # Kernel queue overflow: request an ordinary full rescan.
                            self.index.last_scan=0;continue
                        if directory and (not name or (not name.startswith('.') and name not in SKIP)):
                            path=directory/name
                            if self.index.allowed(path):pending.add(path);changed=time.monotonic()
                if pending and time.monotonic()-changed>.35:
                    try:
                        self.index.update_paths(pending,self.add);pending.clear();self.notify()
                    except Exception:
                        # A large extraction transaction can briefly own the writer.
                        changed=time.monotonic()
        finally:os.close(self.fd)
