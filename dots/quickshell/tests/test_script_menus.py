import importlib.machinery
import importlib.util
import json
import os
from pathlib import Path
import subprocess
import tempfile
import time
import unittest
from urllib.parse import quote

REPO=Path(__file__).resolve().parents[3]
SCRIPTS=REPO/'dots/.scripts/quickshell'
loader=importlib.machinery.SourceFileLoader('bookmenu',str(REPO/'dots/quickshell/scripts/bookmarks-menu.py'))
spec=importlib.util.spec_from_loader(loader.name,loader);bookmenu=importlib.util.module_from_spec(spec);loader.exec_module(bookmenu)


class ScriptMenusTests(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory();self.addCleanup(self.temp.cleanup)
        self.root=Path(self.temp.name);self.config=self.root/'config';self.home=self.root/'Home a';self.home.mkdir()
        self.bin=self.root/'bin';self.bin.mkdir();self.log=self.root/'actions.jsonl'
        self.env=dict(os.environ,HOME=str(self.home),XDG_CONFIG_HOME=str(self.config),PATH=str(self.bin)+os.pathsep+os.environ['PATH'],ACTION_LOG=str(self.log),MENU_RETURN='test',MENU_CODE='0')
        self.write(self.config/'hypr/dots/.scripts/variables','TERMINAL=kitty\nhypr_text() { printf "%s" "$1"; }\n')
        self.write(self.config/'quickshell/scripts/menu-client.py', '''#!/usr/bin/env python3
import os,sys,json
if '--input' not in sys.argv:sys.stdin.read()
if int(os.environ['MENU_CODE']):sys.exit(int(os.environ['MENU_CODE']))
if '--web' in sys.argv:
    engine=sys.argv[sys.argv.index('--engine')+1] if '--engine' in sys.argv else ''
    print(json.dumps({'engine':os.environ.get('MENU_WEB_ENGINE') or engine or 'g','query':os.environ['MENU_RETURN']}))
else:print(os.environ['MENU_RETURN'])
''')
        self.write(self.config/'quickshell/scripts/bookmarks-menu.py',(REPO/'dots/quickshell/scripts/bookmarks-menu.py').read_text())
        self.write(self.config/'quickshell/scripts/web-search.py',(REPO/'dots/quickshell/scripts/web-search.py').read_text())
        self.write(self.config/'quickshell/assets/WebSearchEngines.json',(REPO/'dots/quickshell/assets/WebSearchEngines.json').read_text())
        self.write(self.config/'hypr/language/text.py','import sys\nprint(sys.argv[1])\n')
        for name in ['xdg-open','kitty','dolphin','set-env','wallpaper']:
            self.write(self.bin/name,'''#!/usr/bin/env python3
import os,sys,json
with open(os.environ['ACTION_LOG'],'a') as f:f.write(json.dumps([os.path.basename(sys.argv[0]),*sys.argv[1:]])+'\\n')
''')
        self.write(self.bin/'herdr','#!/bin/sh\nprintf "NAME ID\\nproject-a 123\\n"\n')

    def write(self,path,source):
        path.parent.mkdir(parents=True,exist_ok=True);path.write_text(source);path.chmod(0o755)

    def run_script(self,name,*args,choice='test',code=0):
        return subprocess.run([str(SCRIPTS/name),*args],capture_output=True,text=True,env=dict(self.env,MENU_RETURN=choice,MENU_CODE=str(code)),timeout=5)

    def actions(self):
        for _ in range(30):
            if self.log.exists():break
            time.sleep(.02)
        return [json.loads(line) for line in self.log.read_text().splitlines()] if self.log.exists() else []

    def test_direct_searches_encode_unicode_and_shell_characters(self):
        query='niño & una + otra? #test'
        for engine,prefix in [('google','https://www.google.com/search?q='),('bing','https://www.bing.com/search?q='),('yandex','https://yandex.com/search/?text='),('brave','https://search.brave.com/search?q=')]:
            result=self.run_script('simple-websearch',engine,choice=query)
            self.assertEqual(result.returncode,0,result.stderr)
            self.assertEqual(self.actions()[-1],['xdg-open',prefix+quote(query,safe='')])

    def test_unified_search_uses_the_engine_returned_by_the_gui(self):
        self.env['MENU_WEB_ENGINE']='br'
        result=self.run_script('websearch',choice='a normal query')
        self.assertEqual(result.returncode,0,result.stderr)
        self.assertEqual(self.actions(),[['xdg-open','https://search.brave.com/search?q=a%20normal%20query']])

    def test_unified_search_rejects_an_unknown_engine(self):
        self.env['MENU_WEB_ENGINE']='not-an-engine'
        result=self.run_script('websearch',choice='normal query')
        self.assertEqual(result.returncode,2)
        self.assertFalse(self.log.exists())

    def test_cancelled_prompt_never_opens_an_application(self):
        self.assertEqual(self.run_script('simple-websearch','google',code=1).returncode,1)
        self.assertFalse(self.log.exists())

    def test_places_pass_absolute_path_with_spaces(self):
        folder=self.home/'Folder with spaces';folder.mkdir()
        result=self.run_script('placesmenu','open_with_filemager',choice=str(folder))
        self.assertEqual(result.returncode,0,result.stderr)
        self.assertEqual(self.actions(),[['dolphin',str(folder)]])

    def test_herdr_preserves_terminal_and_selected_session(self):
        result=self.run_script('herdr_session',choice='project-a')
        self.assertEqual(result.returncode,0,result.stderr)
        self.assertEqual(self.actions(),[['kitty','--title=CodeSession','-e','herdr','session','attach','project-a']])

    def test_bookmarks_duplicate_names_and_literal_targets(self):
        target='https://example.invalid/?a=1&b=$(not-a-command)'
        path=self.root/'bookmarks';path.write_text('Same::/tmp/one\nSame::'+target+'\n')
        result=self.run_script('bookmenu','-b',str(path),'-co','xdg-open',choice='1')
        self.assertEqual(result.returncode,0,result.stderr)
        self.assertEqual(self.actions(),[['xdg-open',target]])
        self.assertEqual(bookmenu.parse_bookmarks('A :: x::y\n# skip\ninvalid\n'),[('A','x::y')])

    def test_configs_keep_terminal_arguments_and_expand_home(self):
        path=self.root/'configs';path.write_text('Editor::~/a file.lua\n')
        result=self.run_script('bookmenu','-b',str(path),'-co','kitty --title=MyConfigs -e nvim',choice='0')
        self.assertEqual(result.returncode,0,result.stderr)
        self.assertEqual(self.actions(),[['kitty','--title=MyConfigs','-e','nvim',str(self.home/'a file.lua')]])

    def test_wallpaper_selection_keeps_path_and_existing_apply_actions(self):
        pictures=self.home/'Pictures';pictures.mkdir();image=pictures/'one image.png';image.write_bytes(b'fixture')
        self.write(self.config/'hypr/dots/.scripts/utils/wallpaper/variables/vars',f'WALL_DIRECTORY={str(pictures)!r}\nset_env={str(self.bin/"set-env")!r}\nwallpaper_scripts={str(self.bin)!r}\n')
        result=self.run_script('wallpaper_picker',choice=str(image))
        self.assertEqual(result.returncode,0,result.stderr)
        self.assertEqual(self.actions(),[['set-env','background',str(image)],['wallpaper']])


if __name__=='__main__':unittest.main()
