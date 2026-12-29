"""The brightness of each screen: which one changes, how, and what the bar shows of it."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path('/usr/lib/qt6/bin/qmltestrunner')
STUBS = {
    'Scope': 'Item {}',
    'Process': 'Item { default property alias inside: holder.data; Item { id: holder } property var command: []; property bool running: false; property QtObject stdout; signal exited(int exitCode, int exitStatus) }',
    'StdioCollector': 'QtObject { property string text: ""; signal streamFinished }',
    'IpcHandler': 'QtObject { property string target }',
}
TEST = '''import QtQuick
import QtTest
import "services"
TestCase {
 id: test; name: "ScreenBrightness"
 property var light: null
 property var reader: null
 property var writer: null
 QtObject { id: gamma; property int brightness: 70; property var calls: []; function setBrightness(v) { calls = calls.concat([v]) } function request(a) { calls = calls.concat([a]) } }
 Component { id: made; BrightnessState { sunset: gamma } }
 SignalSpy { id: steps; signalName: "stepped" }
 function processes(item) { return Array.from(item.data).filter(c => c.command !== undefined) }
 function init() {
  Quickshell.calls = []; Quickshell.screens = [{name: "HDMI-A-1"}, {name: "eDP-1"}]; gamma.calls = [];
  light = createTemporaryObject(made, test); [reader, writer] = processes(light); steps.target = light; steps.clear();
 }
 function answer(text) { reader.running = false; reader.stdout.text = text; reader.stdout.streamFinished(); }
 function end(code) { writer.running = false; writer.exited(code, 0); wait(1); }
 function sent() { return writer.command.slice(1).join(" ") }
 function test_each_screen_has_its_own_level() {
  verify(reader.running); verify(!light.ready("eDP-1")); verify(!light.ready("HDMI-A-1"));
  answer("panel 80 100\\nHDMI-A-1 45 50\\n");
  compare(light.level("eDP-1"), 80); compare(light.level("HDMI-A-1"), 45); compare(light.minimum("eDP-1"), 5);
  light.change("HDMI-A-1", 30); verify(writer.running); compare(sent(), "set HDMI-A-1 30 50"); verify(writer.command[0].endsWith("/externalBrightness"));
  compare(light.level("HDMI-A-1"), 30); compare(light.level("eDP-1"), 80);
  end(0); light.change("eDP-1", 2); compare(sent(), "set 5"); verify(writer.command[0].endsWith("/brightness")); compare(gamma.calls.length, 0);
 }
 function test_only_the_last_value_waits_for_a_slow_monitor() {
  answer("panel 80 100\\nHDMI-A-1 45 100\\n");
  for (const v of [40, 35, 30]) light.change("HDMI-A-1", v);
  light.change("eDP-1", 60); compare(sent(), "set HDMI-A-1 40 100");
  end(0); compare(sent(), "set HDMI-A-1 30 100"); end(0); compare(sent(), "set 60"); end(0); verify(!writer.running);
 }
 function test_a_reading_does_not_undo_a_change() {
  answer("panel 80 100\\nHDMI-A-1 45 100\\n");
  light.refresh(); light.change("HDMI-A-1", 20); answer("panel 80 100\\nHDMI-A-1 45 100\\n"); compare(light.level("HDMI-A-1"), 20);
  light.refresh(); answer("panel 80 100\\nHDMI-A-1 45 100\\n"); compare(light.level("HDMI-A-1"), 20); // still being written
  end(0); light.refresh(); answer("panel 80 100\\n"); compare(light.level("HDMI-A-1"), 20); // asleep: it keeps what it had
  light.change("HDMI-A-1", 90); end(1); verify(reader.running); answer("panel 80 100\\nHDMI-A-1 20 100\\n"); compare(light.level("HDMI-A-1"), 20);
 }
 function test_the_wheel_takes_steps_of_ten() {
  answer("panel 80 100\\nHDMI-A-1 45 100\\n");
  light.step("HDMI-A-1", 1); compare(light.level("HDMI-A-1"), 50); compare(steps.count, 1); compare(steps.signalArguments[0][0], "HDMI-A-1");
  light.step("HDMI-A-1", -1); compare(light.level("HDMI-A-1"), 40);
  light.step("eDP-1", -1); compare(Quickshell.calls.length, 1); compare(Quickshell.calls[0][1], "down"); compare(steps.count, 2);
  light.heard(70); compare(light.level("eDP-1"), 70);
 }
 function test_a_monitor_without_it_darkens_the_image() {
  light.change("HDMI-A-1", 50); light.step("HDMI-A-1", 1); compare(gamma.calls.length, 0); // not known yet
  answer("panel 80 100\\n");
  verify(light.ready("HDMI-A-1")); verify(!light.own("HDMI-A-1")); compare(light.level("HDMI-A-1"), 70); compare(light.minimum("HDMI-A-1"), 10);
  light.change("HDMI-A-1", 50); light.step("HDMI-A-1", 1); light.step("HDMI-A-1", -1); compare(gamma.calls, [50, "increase", "decrease"]); verify(!writer.running);
 }
 function test_a_monitor_that_goes_away_is_forgotten() {
  answer("panel 80 100\\nHDMI-A-1 45 100\\n");
  Quickshell.screens = [{name: "eDP-1"}]; verify(!light.asked); tryCompare(reader, "running", true, 4000); answer("panel 80 100\\n");
  compare(Object.keys(light.levels), ["eDP-1"]);
 }
}
'''


class ScreenBrightnessTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test unavailable')
    def test_screens(self):
        with tempfile.TemporaryDirectory() as directory:
            services = Path(directory) / 'services'
            services.mkdir()
            for name, body in STUBS.items():
                (services / f'{name}.qml').write_text(f'import QtQuick\n{body}\n')
            (services / 'Quickshell.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject { property var calls: []; property var screens: []; function env(n) { return "/home/x" } function execDetached(c) { calls = calls.concat([c]) } }\n')
            source = (ROOT / 'services/BrightnessState.qml').read_text().splitlines(True)
            (services / 'BrightnessState.qml').write_text(''.join(line for line in source if not line.startswith('import Quickshell')))
            (services / 'qmldir').write_text('singleton Quickshell 1.0 Quickshell.qml\nBrightnessState 1.0 BrightnessState.qml\n' + ''.join(f'{name} 1.0 {name}.qml\n' for name in STUBS))
            (Path(directory) / 'tst_light.qml').write_text(TEST)
            result = subprocess.run([str(RUNNER), '-input', str(Path(directory) / 'tst_light.qml')], capture_output=True, text=True, timeout=60, env={**os.environ, 'QT_QPA_PLATFORM': 'offscreen'})
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)


if __name__ == '__main__':
    unittest.main()
