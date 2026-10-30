"""Opt-in Wayland GPU check; run only with an idle dock in an unlocked session."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]

class DockNativePreparationTests(unittest.TestCase):
    @unittest.skipUnless(os.environ.get('QS_NATIVE_DOCK_TEST') == '1', 'opt-in native GPU test')
    def test_hidden_preparation_layer_receives_frame_callbacks_on_each_output(self):
        self.assertIsNotNone(shutil.which('qs'))
        self.assertNotEqual(subprocess.run(['pgrep','-x','hyprlock'],capture_output=True).returncode,0,'session locked')
        plugins=json.loads(subprocess.check_output(['hyprctl','-j','plugin','list'],text=True))
        self.assertTrue(any(p['name']=='quickshell-snap' for p in plugins),'bridge unavailable')
        with tempfile.TemporaryDirectory() as directory:
            fixture=Path(directory)
            for name in ['modules','core','widgets','services','assets']:
                (fixture/name).symlink_to(ROOT/name,target_is_directory=True)
            source=(ROOT/'tests/native/dock-preparation.qml').read_text().replace('"../../modules/dock"','"modules/dock"').replace('"../../assets/','"assets/')
            (fixture/'shell.qml').write_text(source)
            result=subprocess.run(['qs','-p',str(fixture/'shell.qml')],capture_output=True,text=True,timeout=8)
        output=result.stdout+'\n'+result.stderr
        self.assertEqual(result.returncode,0,output)
        self.assertNotIn('DOCK_PREPARE_TIMEOUT',output,output)
        monitors=json.loads(subprocess.check_output(['hyprctl','-j','monitors'],text=True))
        for monitor in monitors:
            self.assertIn('DOCK_PREPARED '+monitor['name'],output,output)

if __name__ == '__main__':
    unittest.main()
