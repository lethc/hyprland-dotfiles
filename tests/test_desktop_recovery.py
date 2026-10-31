import importlib.machinery
import importlib.util
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
from unittest.mock import patch

ROOT=Path(__file__).resolve().parents[1]
SCRIPT=ROOT/'dots/.scripts/backup_configs/restore_without_quickshell'
loader=importlib.machinery.SourceFileLoader('recovery',str(SCRIPT))
spec=importlib.util.spec_from_loader(loader.name,loader)
r=importlib.util.module_from_spec(spec);loader.exec_module(r)

class RecoveryTests(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory();self.addCleanup(self.temp.cleanup)
        base=Path(self.temp.name);self.repo=base/'hypr';self.config=base/'config'
        self.config.mkdir()
        self.patch=patch.multiple(r,REPO=self.repo,CONFIG=self.config,BACKUPS=self.repo/'backups/desktop-recovery')
        self.patch.start();self.addCleanup(self.patch.stop)
        for name in r.FILES:
            p=self.repo/name;p.parent.mkdir(parents=True,exist_ok=True)
            p.write_text('current '+name)
        for name in r.FILES[:4]: (self.repo/name).write_bytes((ROOT/name).read_bytes())
        key=self.repo/'config/keybind.lua';key.write_text(r.route_keys(key.read_text(),'quickshell'))
        (self.repo/'config/autostart.lua').write_text('hl.exec_cmd([[quickshell]])\n')
        (self.repo/'dots/waybar/config.jsonc').write_text('{"output": "HDMI-A-1"}')
        for name in ('rofi','waybar','swaync'):
            p=self.repo/'dots'/name;p.mkdir(exist_ok=True)
            (p/'personal').write_text('preserve me')
            (self.config/name).symlink_to(p,target_is_directory=True)

    def test_snapshot_apply_undo_preserves_files_symlinks_and_personal_data(self):
        originals={name:(self.repo/name).read_bytes() for name in r.FILES}
        backup=r.snapshot()
        def result(*args,**kwargs):
            return subprocess.CompletedProcess(args,0,'ok\n' if args[1]=='reload' else '', '')
        with patch.object(r,'command',side_effect=result),patch.object(r,'start'):
            r.apply(backup)
        key=(self.repo/'config/keybind.lua').read_text()
        self.assertNotIn('quickshell ipc',key)
        self.assertIn('legacy_actions.py',key)
        self.assertEqual(r.route_keys(key,'quickshell').encode(),originals['config/keybind.lua'])
        self.assertEqual((self.repo/'config/window_rule.lua').read_text().count('geometry.on_open'),1)
        self.assertIn('[[waybar]]',(self.repo/'config/autostart.lua').read_text())
        self.assertIn('[[swaync]]',(self.repo/'config/autostart.lua').read_text())
        self.assertIn('"output": ["*"]',(self.repo/'dots/waybar/config.jsonc').read_text())
        r.restore(backup)
        for name,data in originals.items():self.assertEqual((self.repo/name).read_bytes(),data)
        for name in ('rofi','waybar','swaync'):
            self.assertTrue((self.config/name).is_symlink())
            self.assertEqual((self.config/name/'personal').read_text(),'preserve me')

    def fake_command(self,*args,**kwargs):
        return subprocess.CompletedProcess(args,0,'ok\n' if len(args)>1 and args[1]=='reload' else '', '')

    def test_repeated_switches_preserve_edits_in_both_profiles(self):
        modern=(self.repo/'config/keybind.lua').read_bytes()
        with patch.object(r,'preflight'),patch.object(r,'stop_shell'),patch.object(r,'unpark'),patch.object(r,'command',side_effect=self.fake_command),patch.object(r,'start'),patch.object(r.shutil,'which',return_value='/usr/bin/qs'):
            r.switch_profile('legacy')
            self.assertEqual(r.current_mode(),'legacy')
            legacy_key=self.repo/'config/keybind.lua'
            legacy_key.write_text(legacy_key.read_text()+'\n-- my legacy customization\n')
            customized=legacy_key.read_bytes()
            r.switch_profile('quickshell')
            self.assertEqual(r.current_mode(),'quickshell')
            self.assertEqual(legacy_key.read_bytes(),r.route_keys(customized.decode(),'quickshell').encode())
            legacy_key.write_text(legacy_key.read_text()+'\n-- my modern customization\n')
            modern=legacy_key.read_bytes()
            r.switch_profile('legacy')
            self.assertEqual(legacy_key.read_bytes(),r.route_keys(modern.decode(),'legacy').encode())
            r.switch_profile('quickshell')
            self.assertEqual(legacy_key.read_bytes(),modern)
            before=len(list(r.BACKUPS.glob('*/manifest.json')))
            r.switch_profile('quickshell')
            self.assertEqual(len(list(r.BACKUPS.glob('*/manifest.json'))),before)

    def test_failed_activation_rolls_back_files_and_profile_pointers(self):
        original=(self.repo/'config/keybind.lua').read_bytes()
        real_apply=r.apply
        def fail(destination):
            real_apply(destination)
            raise RuntimeError('simulated activation failure')
        with patch.object(r,'preflight'),patch.object(r,'stop_shell'),patch.object(r,'unpark'),patch.object(r,'command',side_effect=self.fake_command),patch.object(r,'start'),patch.object(r,'apply',side_effect=fail),patch.object(r.shutil,'which',return_value='/usr/bin/qs'):
            with self.assertRaisesRegex(RuntimeError,'simulated'):
                r.switch_profile('legacy')
        self.assertEqual(r.current_mode(),'quickshell')
        self.assertEqual((self.repo/'config/keybind.lua').read_bytes(),original)
        self.assertFalse((r.BACKUPS/'profiles.json').exists())

    def test_missing_quickshell_snapshot_never_overwrites_current_profile(self):
        (self.repo/'config/autostart.lua').write_text('hl.exec_cmd([[waybar]])\n')
        with patch.object(r.shutil,'which',return_value='/usr/bin/qs'):
            with self.assertRaisesRegex(ValueError,'No hay un respaldo'):
                r.switch_profile('quickshell')
        self.assertFalse(r.BACKUPS.exists())

    def test_existing_legacy_snapshots_repair_output_wildcard(self):
        bar=self.repo/'dots/waybar/config.jsonc'
        bar.write_text('{"output": "*"}')
        with patch.object(r,'command',side_effect=self.fake_command),patch.object(r,'start'):
            r.activate('legacy',self.repo)
        self.assertEqual(bar.read_text(),'{"output": ["*"]}')

    def test_notification_activation_follows_the_selected_profile(self):
        for mode in ('legacy','quickshell'):
            with patch.object(r,'command',side_effect=self.fake_command) as execute, patch.object(r,'start'), patch.object(r.shutil,'which',return_value='/usr/bin/qs'):
                r.activate(mode,self.repo)
            calls=[call.args for call in execute.call_args_list]
            policy=('systemctl','--user','unmask','swaync.service') if mode=='legacy' else ('systemctl','--user','mask','--now','swaync.service')
            self.assertIn(policy,calls)
            if mode=='quickshell':
                self.assertLess(calls.index(policy),calls.index(('pkill','-u',str(r.os.getuid()),'-x','swaync')))

    def test_missing_dependencies_fail_before_mutation(self):
        with patch.object(r.shutil,'which',return_value=None):
            with self.assertRaisesRegex(ValueError,'Faltan:'):r.preflight()
        self.assertFalse(r.BACKUPS.exists())

    def test_restore_rejects_untrusted_locations(self):
        with self.assertRaises(ValueError):r.restore(Path(self.temp.name))

    def test_old_legacy_profile_is_never_reused(self):
        r.BACKUPS.mkdir(parents=True)
        (r.BACKUPS/'profiles.json').write_text('{"version":1,"profiles":{"quickshell":"modern","legacy":"historical"}}')
        self.assertEqual(r.load_profiles(),{'quickshell':'modern'})
        self.assertIsNone(r.saved_profile(r.load_profiles(),'legacy'))

    def test_router_keeps_current_shortcuts_and_custom_bindings(self):
        text=r.route_keys((ROOT/'config/keybind.lua').read_text(),'quickshell')+'\n-- personal shortcut\nhl.bind("SUPER + F12",hl.dsp.window.close())\n'
        legacy=r.route_keys(text,'legacy')
        self.assertEqual(r.route_keys(legacy,'quickshell'),text)
        self.assertIn('super .. " + SPACE"',legacy)
        self.assertIn('super .. " + S"',legacy)
        self.assertIn('SUPER + F12',legacy)

    def test_gui_routes_use_alternatives_without_running_them(self):
        path=r.HERE/'legacy_actions.py'
        spec=importlib.util.spec_from_file_location('legacy_actions',path)
        actions=importlib.util.module_from_spec(spec);spec.loader.exec_module(actions)
        for args,expected in [
            (['launcher','toggle'],'rofi'),
            (['search','open','clipboard'],'clipse-gui.sh'),
            (['search','open','web'],'websearch'),
            (['search','open','herdr'],'herdr_session'),
            (['settings','toggle'],'swaync-client'),
        ]:
            command=actions.dispatch(args)
            self.assertTrue(any(expected in arg for arg in command))
            self.assertNotIn('quickshell ipc',' '.join(command))
        self.assertEqual(actions.dispatch(['controls','finishEditing']),[])
        with self.assertRaises(ValueError):actions.dispatch(['unknown','action'])

    def test_legacy_templates_parse(self):
        for path in (r.HERE/'legacy/rofi').iterdir():
            subprocess.run(['bash','-n',str(path)],check=True)

if __name__=='__main__':unittest.main()
