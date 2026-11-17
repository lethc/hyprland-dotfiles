"""Bar popups enter from the bar's edge; Quick Settings views slide by depth."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path(os.environ.get('QMLTESTRUNNER', '/usr/lib/qt6/bin/qmltestrunner'))


class BarRevealTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test unavailable')
    def test_direction_follows_bar_and_view_depth(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for name in ['core', 'widgets']:
                (root / name).mkdir()
            for name in ['BarReveal', 'ViewSlide']:
                shutil.copyfile(ROOT / f'widgets/{name}.qml', root / f'widgets/{name}.qml')
            (root / 'core/DesktopStyle.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject { property bool bottom: false }')
            (root / 'core/qmldir').write_text('singleton DesktopStyle 1.0 DesktopStyle.qml\n')
            (root / 'tst_reveal.qml').write_text('''import QtQuick
import QtTest
import "core"
import "widgets"
TestCase {
 id: test; name: "BarReveal"; when: windowShown; width: 300; height: 300; visible: true
 Rectangle { id: popup; property bool open: false; width: 100; height: 80; visible: open
  BarReveal { id: reveal; shown: popup.open } }
 Item { id: page; property string key: "grid"; property bool forward: true; width: 200; height: 200
  Rectangle { id: view; width: 100; height: 100; ViewSlide { id: slide; key: page.key; forward: page.forward } } }
 function test_popup_enters_from_the_bar_edge() {
  DesktopStyle.bottom = false; popup.open = true;
  tryVerify(() => reveal.progress > 0 && reveal.progress < 1, 1000);
  verify(reveal.shift.y < 0, "a top bar starts the popup above its place");
  verify(popup.opacity < 1);
  tryCompare(reveal, "progress", 1, 1000); compare(reveal.shift.y, 0); compare(popup.opacity, 1);
  popup.open = false; DesktopStyle.bottom = true; popup.open = true;
  tryVerify(() => reveal.progress > 0 && reveal.progress < 1, 1000);
  verify(reveal.shift.y > 0, "a bottom bar starts the popup below its place");
  tryCompare(reveal, "progress", 1, 1000);
 }
 function test_views_slide_from_the_right_forward_and_left_back() {
  page.forward = true; page.key = "wifi";
  tryVerify(() => slide.progress > 0 && slide.progress < 1, 1000); verify(slide.shift.x > 0);
  tryCompare(slide, "progress", 1, 1000);
  page.forward = false; page.key = "grid";
  tryVerify(() => slide.progress > 0 && slide.progress < 1, 1000); verify(slide.shift.x < 0);
  tryCompare(slide, "progress", 1, 1000);
  view.visible = false; page.key = "vpn"; wait(50); compare(slide.progress, 1);
 }
}
''')
            result = subprocess.run([str(RUNNER), '-input', str(root / 'tst_reveal.qml')],
                                    env={**os.environ, 'QT_QPA_PLATFORM': 'offscreen'},
                                    capture_output=True, text=True, timeout=30)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)


if __name__ == '__main__':
    unittest.main()
