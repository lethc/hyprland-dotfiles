"""i3 desktop style: workspace order, tab titles and the i3status-style line."""
import importlib.util
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path('/usr/lib/qt6/bin/qmltestrunner')
spec = importlib.util.spec_from_file_location('i3_status', ROOT / 'scripts/i3_status.py')
status = importlib.util.module_from_spec(spec)
spec.loader.exec_module(status)


class I3StatusTests(unittest.TestCase):
    def test_formats_fill_longest_placeholder_first(self):
        self.assertEqual(status.fill('%status %percentage %p', {'status': 'BAT', 'percentage': '50%', 'p': 'x'}),
                         'BAT 50% x')
        self.assertEqual(status.size(1536 * 1024 ** 2), '1.5 GiB')

    def test_every_default_module_has_a_probe(self):
        for module in status.DEFAULT['modules']:
            self.assertIn(module['type'], status.PROBES)
        shipped = json.loads((ROOT / 'config/i3-status.json').read_text())
        self.assertEqual([m['type'] for m in shipped['modules']], [m['type'] for m in status.DEFAULT['modules']])

    def test_probes_return_text_and_known_colour(self):
        for module in status.DEFAULT['modules']:
            result = status.PROBES[module['type']](module)
            if result is None:  # Hardware this machine does not have is hidden.
                continue
            text, colour = result
            self.assertIsInstance(text, str)
            self.assertIn(colour, ('', 'good', 'degraded', 'bad'))

    def test_saved_copies_gain_new_default_modules_in_place(self):
        saved = {'modules': [{'type': 'memory', 'format': 'M'}, {'type': 'tztime', 'format': 'T'}]}
        merged = status.with_new_modules(saved)
        types = [m['type'] for m in merged['modules']]
        self.assertEqual(types.index('volume'), types.index('tztime') - 1)
        self.assertEqual(merged['modules'][types.index('memory')]['format'], 'M')
        self.assertEqual(status.volume({'format': 'V %volume'}), ('V %volume', ''))

    def test_internet_module_reports_latency_and_outage(self):
        module = {'format_up': 'Net: %latency ms', 'format_down': 'Net: offline', 'slow_threshold': 250}
        status.internet_thread.append(object())  # Keep the real network probe out of the test.
        try:
            status.internet_state.update(checked=False, latency=None)
            self.assertEqual(status.internet(module), ('Net: …', ''))
            status.internet_state.update(checked=True, latency=None)
            self.assertEqual(status.internet(module), ('Net: offline', 'bad'))
            status.internet_state.update(latency=40)
            self.assertEqual(status.internet(module), ('Net: 40 ms', 'good'))
            status.internet_state.update(latency=400)
            self.assertEqual(status.internet(module), ('Net: 400 ms', 'degraded'))
        finally:
            status.internet_thread.clear()

    def test_network_speed_block_carries_formats_and_layout(self):
        module = {'format_download': 'D %down', 'format_upload': 'U %up', 'layout': 'inline'}
        self.assertEqual(status.network_speed(module), ('D %down', ''))
        self.assertIn('network_speed', [m['type'] for m in status.DEFAULT['modules']])

    def test_load_threshold_marks_bad(self):
        text, colour = status.load({'format': 'L %1min', 'max_threshold': -1})
        self.assertTrue(text.startswith('L '))
        self.assertEqual(colour, 'bad')


@unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test unavailable')
class I3LogicTests(unittest.TestCase):
    def test_workspaces_tabs_and_colours(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            shutil.copyfile(ROOT / 'modules/bar/I3Logic.js', root / 'I3Logic.js')
            (root / 'tst_i3.qml').write_text('''import QtQuick
import QtTest
import "I3Logic.js" as I3
TestCase {
 name: "I3Logic"
 function ws(name, monitor, titles, extra) {
  return Object.assign({name: name, monitor: {name: monitor}, toplevels: {values: titles.map((t, i) => ({title: t, address: "0x" + name + i, activated: false}))},
   lastIpcObject: {lastwindow: "0x" + name + "1", lastwindowtitle: "stale"}}, extra || {});
 }
 function test_order_filters_and_labels() {
  const list = [ws("10", "A", ["x"]), ws("L:extraOne", "A", []), ws("2", "A", ["y"]), ws("special:notes", "A", ["n"]), ws("3", "B", ["z"])];
  compare(I3.workspaces(list, "A").map(w => w.name), ["2", "10", "L:extraOne"]);
  compare(I3.tabs(list, "A").map(w => w.name), ["2", "10"]);
  compare(I3.label("L:extraOne"), "extraOne");
  compare(I3.label("4"), "4");
 }
 function test_title_prefers_focused_then_last_window() {
  const w = ws("2", "A", ["Emacs", "Firefox"]);
  compare(I3.title(w), "Firefox");
  w.toplevels.values[0].activated = true;
  compare(I3.title(w), "Emacs");
  compare(I3.title(ws("5", "A", [])), "stale");
 }
 function test_block_keys_are_stable_and_unique() {
  const blocks = [{name: "disk", text: "1"}, {name: "cpu_temperature"}, {name: "disk", text: "2"}];
  compare(I3.blockKeys(blocks), ["i3:disk", "i3:cpu_temperature", "i3:disk#1"]);
  compare(I3.blockKeys([{name: "disk", text: "other"}, {name: "x"}]).slice(0, 1), ["i3:disk"]);
  compare(I3.blockKeys(undefined), []);
  compare(I3.blockFor(blocks, "i3:disk#1").text, "2");
  compare(I3.blockFor(blocks, "i3:load"), null);
  verify(I3.isBlock("i3:disk"));
  verify(!I3.isBlock("tray:Fcitx"));
  verify(!I3.isBlock(""));
 }
 function test_gaps_follow_the_neighbour() {
  compare(I3.gap("", "i3:disk"), 0);
  compare(I3.gap("i3:cpu", "i3:disk"), 13);
  compare(I3.gap("tray:a", "i3:disk"), 8);
  compare(I3.gap("i3:disk", "tray:a"), 12);
  compare(I3.gap("tray:a", "tray:b"), 6);
 }
 function test_colour_classes() {
  compare(I3.colorClass({active: true}, true), "focused");
  compare(I3.colorClass({active: true}, false), "active");
  compare(I3.colorClass({active: false}, true), "inactive");
  compare(I3.colorClass({active: true, urgent: true}, true), "urgent");
 }
}
''')
            result = subprocess.run([str(RUNNER), '-input', str(root / 'tst_i3.qml')], capture_output=True, text=True,
                                    env={'QT_QPA_PLATFORM': 'offscreen', 'PATH': '/usr/bin'})
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)


if __name__ == '__main__':
    unittest.main()
