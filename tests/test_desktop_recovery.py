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
        self.assertIn('rofi -show drun',key)
        self.assertIn('window_picker.py',key)
        self.assertIn('[[waybar]]',(self.repo/'config/autostart.lua').read_text())
        self.assertIn('[[swaync]]',(self.repo/'config/autostart.lua').read_text())
        self.assertIn('"*"',(self.repo/'dots/waybar/config.jsonc').read_text())
        r.restore(backup)
        for name,data in originals.items():self.assertEqual((self.repo/name).read_bytes(),data)
        for name in ('rofi','waybar','swaync'):
            self.assertTrue((self.config/name).is_symlink())
            self.assertEqual((self.config/name/'personal').read_text(),'preserve me')

    def test_missing_dependencies_fail_before_mutation(self):
        with patch.object(r.shutil,'which',return_value=None):
            with self.assertRaisesRegex(ValueError,'Faltan:'):r.preflight()
        self.assertFalse(r.BACKUPS.exists())

    def test_restore_rejects_untrusted_locations(self):
        with self.assertRaises(ValueError):r.restore(Path(self.temp.name))

    def test_legacy_templates_parse(self):
        for path in (r.HERE/'legacy/config').rglob('*.lua'):
            subprocess.run(['luac','-p',str(path)],check=True)
        for path in (r.HERE/'legacy/rofi').iterdir():
            subprocess.run(['bash','-n',str(path)],check=True)

if __name__=='__main__':unittest.main()
