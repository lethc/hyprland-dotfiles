#!/usr/bin/env python3
"""Bookmark/config selector; labels and targets are data, never shell code."""
import argparse
from collections import Counter
import os
from pathlib import Path
import shlex
import subprocess
import sys

CONFIG = Path(os.environ.get('XDG_CONFIG_HOME', str(Path.home()/'.config')))


def parse_bookmarks(text, separator='::'):
    entries=[]
    for line in text.splitlines():
        if not line.strip() or line.lstrip().startswith('#') or separator not in line:
            continue
        label,target=line.split(separator,1)
        if label.strip() and target.strip():entries.append((label.strip(),target.strip()))
    return sorted(entries,key=lambda entry:entry[0].casefold())


def expand_path(value):
    return os.path.expanduser(os.path.expandvars(value))


def text(key):
    return subprocess.check_output(['python3',str(CONFIG/'hypr/language/text.py'),key],text=True).strip()


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('-b',dest='bookmarks')
    parser.add_argument('-c',dest='config',default=str(CONFIG/'bookmenu/config'))
    parser.add_argument('-co',dest='command')
    parser.add_argument('-p',dest='prompt')
    parser.add_argument('-sp',dest='separator')
    parser.add_argument('-o',action='store_true',dest='echo')
    parser.add_argument('-a',dest='add');parser.add_argument('-r',dest='remove')
    # Historical presentation flags no longer override the shared Qt theme.
    for flag in ['-m','-l','-fn','-nb','-nf','-sb','-sf','-f']:
        parser.add_argument(flag,default=None)
    args=parser.parse_args()
    settings={}
    config=Path(expand_path(args.config))
    if config.is_file():
        for line in config.read_text().splitlines():
            if not line.strip() or line.lstrip().startswith('#') or '=' not in line:continue
            key,value=line.split('=',1);settings[key.strip()]=value.strip()
    path=Path(expand_path(args.bookmarks or settings.get('BookmarksFile') or str(CONFIG/'bookmenu/bookmarks')))
    if args.add:
        with path.open('a') as file:file.write(args.add+'\n')
        return 0
    if args.remove:
        path.write_text(''.join(line for line in path.read_text().splitlines(keepends=True) if not line.startswith(args.remove+'::')))
        return 0
    entries=parse_bookmarks(path.read_text(),args.separator or settings.get('Separator') or '::')
    counts=Counter(label for label,target in entries)
    labels=[label+(' · '+target if counts[label]>1 else '') for label,target in entries]
    prompt=args.prompt or settings.get('PromptText') or 'Select a Bookmark'
    if prompt.lower() in ('select a bookmark','select a config'):
        prompt=text('config.select' if 'config' in prompt.lower() else 'bookmarks.select')
    result=subprocess.run([str(CONFIG/'quickshell/scripts/menu-client.py'),'--index','-p',prompt],
                          input='\n'.join(labels),capture_output=True,text=True)
    if result.returncode:return result.returncode
    index=int(result.stdout.strip())
    if not 0<=index<len(entries):raise ValueError('Invalid bookmark selection')
    target=entries[index][1]
    if target.startswith(('~','/','$HOME','${HOME}')):target=expand_path(target)
    if args.echo:print(target);return 0
    command=shlex.split(os.path.expandvars(args.command or settings.get('Command') or 'xdg-open'))
    if not command:raise ValueError('Empty opener command')
    subprocess.Popen([*command,target],stdin=subprocess.DEVNULL,start_new_session=True)
    return 0


if __name__=='__main__':
    try:sys.exit(main())
    except (OSError,ValueError,subprocess.SubprocessError) as error:
        print(f'bookmenu: {error}',file=sys.stderr);sys.exit(2)
