import importlib.util
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location('menu_client', Path(__file__).parents[1] / 'scripts/menu-client.py')
menu = importlib.util.module_from_spec(spec); spec.loader.exec_module(menu)


class MenuClientTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(); self.addCleanup(self.temp.cleanup)
        self.runtime = Path(self.temp.name)
        patcher = patch.dict(os.environ, {'XDG_RUNTIME_DIR': str(self.runtime)})
        patcher.start(); self.addCleanup(patcher.stop)

    def test_private_request_is_cleaned_and_values_are_plain_data(self):
        value = 'path with spaces; $(echo not-a-command)'
        def ipc(action, token):
            request = self.runtime / 'quickshell-menus' / (token + '.request.json')
            data = json.loads(request.read_text())
            self.assertEqual(request.stat().st_mode & 0o777, 0o600)
            self.assertEqual(request.parent.stat().st_mode & 0o777, 0o700)
            self.assertEqual(data['items'][0]['value'], value)
            self.assertEqual(data['monitor'], 'HDMI-A-1')
            (request.parent / (token + '.result.json')).write_text(json.dumps(dict(id=token,accepted=True,value=value)))
            return 'ok'
        with patch.object(menu, 'focused_monitor', return_value='HDMI-A-1'), patch.object(menu, 'ipc', side_effect=ipc):
            self.assertEqual(menu.choose([value+'\n'], 'Choose'), value)
        self.assertEqual(list((self.runtime/'quickshell-menus').iterdir()), [])

    def test_cancellation_returns_no_selection_and_cleans_runtime(self):
        def ipc(action, token):
            (self.runtime/'quickshell-menus'/(token+'.result.json')).write_text(json.dumps(dict(id=token,accepted=False,value=None)))
            return 'ok'
        with patch.object(menu, 'focused_monitor', return_value='eDP-1'), patch.object(menu, 'ipc', side_effect=ipc):
            self.assertIsNone(menu.choose(['one']))
        self.assertEqual(list((self.runtime/'quickshell-menus').iterdir()), [])

    def test_failed_open_cleans_request_without_rofi_fallback(self):
        with patch.object(menu, 'focused_monitor', return_value='eDP-1'), patch.object(menu, 'ipc', return_value='Could not open'):
            with self.assertRaises(RuntimeError): menu.choose(['one'])
        self.assertEqual(list((self.runtime/'quickshell-menus').iterdir()), [])

    def test_runtime_symlink_is_not_followed(self):
        (self.runtime/'quickshell-menus').symlink_to(self.runtime)
        with self.assertRaises(RuntimeError): menu.runtime_directory()

    def test_relative_display_preserves_full_path_and_image_uri(self):
        value='/home/user/Pictures/una imagen #1.png'
        items=menu.make_items([value+'\n'], '/home/user/Pictures', True)
        self.assertEqual(items[0]['value'],value)
        self.assertEqual(items[0]['label'],'una imagen #1.png')
        self.assertEqual(items[0]['icon'],'file:///home/user/Pictures/una%20imagen%20%231.png')

    def test_input_mode_keeps_unicode_query_out_of_command_line(self):
        def ipc(action,token):
            request=self.runtime/'quickshell-menus'/(token+'.request.json')
            data=json.loads(request.read_text());self.assertEqual(data['initial'],'español & English')
            self.assertEqual(data['mode'],'input');self.assertEqual(data['items'],[])
            request.with_name(token+'.result.json').write_text(json.dumps(dict(id=token,accepted=True,value='español & English')))
            return 'ok'
        with patch.object(menu,'focused_monitor',return_value='eDP-1'),patch.object(menu,'ipc',side_effect=ipc):
            self.assertEqual(menu.choose(input_mode=True,initial='español & English'),'español & English')

    def test_index_mode_keeps_duplicate_labels_independent(self):
        entries=menu.make_items(['Same\n','Same\n'],indices=True)
        self.assertEqual([item['label'] for item in entries],['Same','Same'])
        self.assertEqual([item['value'] for item in entries],['0','1'])

    def test_ipc_retries_only_transient_readiness(self):
        from subprocess import CompletedProcess
        responses=[CompletedProcess([],0,'Not ready to accept queries yet.',''),CompletedProcess([],0,'ok\n','')]
        with patch.object(menu.subprocess,'run',side_effect=responses) as run,patch.object(menu.time,'sleep'):
            self.assertEqual(menu.ipc('open','a'*32),'ok')
        self.assertEqual(run.call_count,2)
        with patch.object(menu.subprocess,'run',return_value=CompletedProcess([],1,'','No running instance')) as run:
            with self.assertRaises(RuntimeError):menu.ipc('open','a'*32)
        self.assertEqual(run.call_count,1)

    def test_web_request_preserves_engine_ids_and_structured_response(self):
        entries=[dict(label='Google',value='g',icon=''),dict(label='Brave',value='br',icon='')]
        value=json.dumps(dict(engine='br',query='no engine name here'))
        def ipc(action,token):
            request=self.runtime/'quickshell-menus'/(token+'.request.json')
            data=json.loads(request.read_text())
            self.assertEqual(data['mode'],'web');self.assertEqual(data['items'],entries);self.assertEqual(data['engine'],'')
            request.with_name(token+'.result.json').write_text(json.dumps(dict(id=token,accepted=True,value=value)))
            return 'ok'
        with patch.object(menu,'focused_monitor',return_value='eDP-1'),patch.object(menu,'ipc',side_effect=ipc):
            self.assertEqual(menu.choose(entries,web_mode=True),value)


if __name__=='__main__': unittest.main()
