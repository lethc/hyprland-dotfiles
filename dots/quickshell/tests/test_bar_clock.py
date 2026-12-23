"""The clock is one button to the eye: its left half opens notifications, the right one the calendar."""
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path('/usr/lib/qt6/bin/qmltestrunner')

SINGLETONS = {
    'Theme': 'property color text: "white"; property color muted: "gray"',
    'Appearance': 'property color hover: "gray"; property color pressed: "gray"; property string barLook: ""; readonly property bool barIslands: ["islands", "mix"].includes(barLook); property color barGlass: "gray"; property color barRim: "gray"; property color barActive: "blue"; property color barActiveRim: "blue"; property int barControlHeight: 20; property string uiFont: "sans"',
    'DesktopStyle': 'property bool i3: false; property bool kali: false; property bool deepin: false; property bool skyline: false',
    'Language': 'property var locale: Qt.locale("es_PE"); function t(s) { return s } function tr(es, en) { return es }',
    'AppearanceSettings': 'property var snapshot: ({}); property var clock: ({clockShowTime: true, clockShowDate: true})',
}
TEST = '''import QtQuick
import QtTest
import "core"
import "bar"
TestCase {
 id: test; name: "BarClock"; when: windowShown; visible: true; width: 400; height: 60
 property var asked: []; property var pointed: []
 readonly property Item clock: slot.item
 Loader {
  id: slot; x: 50; y: 10
  sourceComponent: BarClock {
   width: 160; height: 20
   onCalendarRequested: test.asked.push("calendar")
   onNotificationsRequested: test.asked.push("notifications")
   onMenuRequested: test.asked.push("menu")
   onPointed: tab => test.pointed.push(tab)
  }
 }
 QtObject { id: hub; property string dateTab: "notifications" }
 component Panel: QtObject {
  property bool visible: false; property bool dismissed: false
  function justDismissed(within) { return dismissed }
  function reopen() { dismissed = false; visible = true }
  function clickOutside() { visible = false; dismissed = true }
 }
 Panel { id: notificationCenter }
 Panel { id: deepinCalendar }
 QtObject {
  id: popups
  property var hub: hub
  property var appLauncher; property var windowSwitcher; property var shortcutGuide; property var quickSettings
  property var themePopup; property var trayMenu; property var archLogoMenu; property var cpuPopup; property var ramPopup
  property var diskPopup; property var networkPopup; property var batteryPopup; property var bluetoothPopup
  property var powerMenu; property var taskMenu
  function hidePanels(list) { notificationCenter.visible = false; deepinCalendar.visible = false }
  TOGGLE
 }
 // A new clock has not seen the pointer yet, so the next move comes in from outside.
 function renew() { slot.active = false; slot.active = true; asked = []; pointed = [] }
 function init() {
  renew(); DesktopStyle.deepin = false; hub.dateTab = "notifications";
  for (const p of [notificationCenter, deepinCalendar]) { p.visible = false; p.dismissed = false }
 }
 function test_each_half_asks_for_its_own_panel() {
  mouseClick(clock, 2, 10); mouseClick(clock, 78, 10);
  mouseClick(clock, 82, 10); mouseClick(clock, 157, 10);
  compare(asked, ["notifications", "notifications", "calendar", "calendar"]);
 }
 function test_pointer_coming_in_names_its_half() {
  mouseMove(clock, 20, 10); tryVerify(() => pointed.length > 0); mouseMove(clock, 140, 10); wait(30);
  compare(pointed, ["notifications"]);
  renew(); mouseMove(clock, 140, 10); tryVerify(() => pointed.length > 0); compare(pointed, ["calendar"]);
 }
 function test_a_click_spent_on_closing_still_changes_the_tab() {
  popups.clockPointed("calendar"); verify(!notificationCenter.visible);   // plain hover
  popups.toggleDate("notifications"); notificationCenter.clickOutside();
  popups.clockPointed("notifications"); verify(!notificationCenter.visible);
  popups.clockPointed("calendar"); verify(notificationCenter.visible); compare(hub.dateTab, "calendar");
 }
 function test_right_click_opens_the_menu_on_both_halves() {
  mouseClick(clock, 20, 10, Qt.RightButton); mouseClick(clock, 140, 10, Qt.RightButton);
  compare(asked, ["menu", "menu"]);
 }
 function test_same_half_closes_and_the_other_changes_the_tab() {
  popups.toggleDate("calendar"); verify(notificationCenter.visible); compare(hub.dateTab, "calendar");
  // The press dismisses the panel before the click arrives.
  notificationCenter.clickOutside();
  popups.toggleDate("notifications"); verify(notificationCenter.visible); compare(hub.dateTab, "notifications");
  notificationCenter.clickOutside();
  popups.toggleDate("notifications"); verify(!notificationCenter.visible);
  // Closed long ago: the half decides, not the remembered tab.
  notificationCenter.dismissed = false;
  popups.toggleDate("calendar"); verify(notificationCenter.visible); compare(hub.dateTab, "calendar");
 }
 function test_deepin_keeps_its_own_calendar() {
  DesktopStyle.deepin = true;
  popups.toggleDate("calendar"); verify(deepinCalendar.visible); verify(!notificationCenter.visible);
  deepinCalendar.clickOutside();
  popups.toggleDate("notifications"); verify(!deepinCalendar.visible); verify(notificationCenter.visible);
  popups.toggleDate("calendar"); verify(!notificationCenter.visible);
 }
}
'''


class BarClockTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test is unavailable')
    def test_halves(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for folder in ('core', 'widgets', 'bar'):
                (root / folder).mkdir()
            for name, body in SINGLETONS.items():
                (root / f'core/{name}.qml').write_text(f'pragma Singleton\nimport QtQuick\nQtObject {{ {body} }}\n')
            (root / 'core/qmldir').write_text(''.join(f'singleton {name} 1.0 {name}.qml\n' for name in SINGLETONS))
            shutil.copyfile(ROOT / 'core/ClockFormat.js', root / 'core/ClockFormat.js')
            for name in ('BarTile', 'BarPlate'):
                shutil.copyfile(ROOT / f'widgets/{name}.qml', root / f'widgets/{name}.qml')
            (root / 'widgets/SurfaceEdge.qml').write_text('import QtQuick\nItem { property real radius; property real strength }\n')
            (root / 'widgets/BarTooltip.qml').write_text('import QtQuick\nItem { property var target; property string text; property bool hovered }\n')
            (root / 'widgets/BusyCursor.qml').write_text('import QtQuick\nItem { property bool busy }\n')
            clock = (ROOT / 'modules/bar/BarClock.qml').read_text().replace('import Quickshell\n', '').replace('"../../', '"../')
            (root / 'bar/BarClock.qml').write_text(clock)
            (root / 'bar/SystemClock.qml').write_text(
                'import QtQuick\nQtObject { enum P { Seconds, Minutes } property int precision; property date date: new Date(2026, 11, 22, 20, 51) }\n')
            popups = (ROOT / 'modules/bar/BarPopups.qml').read_text()
            toggle = ''.join(re.search(rf'    function {name}\(tab\) \{{.*?\n    \}}\n', popups, re.S)[0]
                             for name in ('toggleDate', 'clockPointed'))
            (root / 'tst_clock.qml').write_text(TEST.replace('TOGGLE', toggle))
            result = subprocess.run([str(RUNNER), '-input', str(root / 'tst_clock.qml')], text=True, capture_output=True, timeout=60,
                                    env={**os.environ, 'QT_QPA_PLATFORM': 'offscreen', 'QT_QUICK_BACKEND': 'software'})
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertNotIn('ReferenceError', result.stdout + result.stderr)


if __name__ == '__main__':
    unittest.main()
