"""Exercise the real picker logic against the production layout definitions."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path('/usr/lib/qt6/bin/qmltestrunner')

class SnapPickerTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test unavailable')
    def test_responsive_options_and_drop_coordinates(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            shutil.copyfile(ROOT/'panels/SnapLogic.js', root/'SnapLogic.js')
            catalog = json.loads((ROOT/'assets/SnapLayouts.json').read_text())['layouts']
            source = (ROOT/'tests/qml/tst_snap_layout.qml').read_text()
            source = source.replace('../../panels/SnapLogic.js', 'SnapLogic.js')
            checks = (ROOT/'tests/fixtures/snap_picker.qml.inc').read_text()
            checks = checks.replace('property var catalog: []', 'property var catalog: '+json.dumps(catalog))
            source = source.replace('    function test_each_zone_center', checks+'    function test_each_zone_center')
            fixture = root/'tst_snap_layout.qml'
            fixture.write_text(source)
            result = subprocess.run([str(RUNNER), '-input', str(fixture)],
                env={**os.environ, 'QT_QPA_PLATFORM':'offscreen'}, capture_output=True, text=True, timeout=20)
            self.assertEqual(result.returncode, 0, result.stdout+result.stderr)

if __name__ == '__main__':
    unittest.main()
