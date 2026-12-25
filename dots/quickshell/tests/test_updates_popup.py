"""The panel of the updates: pacman and the AUR side by side, each with its own scroll, in a panel as tall as they need."""
from pathlib import Path
import shutil
import unittest

from tests import test_recording_control as audio
from tests import test_screen_recorder as recorder

ROOT = Path(__file__).resolve().parents[1]

PANEL = '''import QtQuick
import QtTest
import "panels"
TestCase {
 id: test; name: "UpdatesPopup"; when: windowShown; visible: true; width: 1000; height: 800
 Item { id: bar; width: 1000; height: 24; property var screen: ({width: 1366, height: 768}) }
 QtObject {
  id: updates
  property var packages: []; property int count: packages.length; property bool known: true; property bool busy: false; property string error: ""
  property bool upgrading: false; property bool upgradeFinished: false; property var upgradeResult: null; property var upgradeStatus: ({}); property var upgradeLog: []
  property var upgradeStartedAt: null; property var upgradeEndedAt: null; property string upgradeReached: ""; property bool passwordRequested: false
  property string upgradeStageLabel: ""; property var snapshot: ({checkedAt: Date.now() / 1000}); property var calls: []
  function sourceTitle(source) { return source }
  function countLabel(source) { return String(packages.filter(p => p.source === source).length) }
  function sourceEmptyText(source) { return "none of " + source }
  function refresh(force) { calls = calls.concat(["refresh"]) }
  function upgrade(simulate) { calls = calls.concat(["upgrade"]) }
 }
 UpdatesPopup { id: popup; barWindow: bar; state: updates; width: implicitWidth; height: implicitHeight }
 function make(source, count) { return Array.from({length: count}, (_, i) => ({name: source + i, source: source, oldVersion: "1.0-1", newVersion: "1.1-1"})) }
 function lines(card) { const list = findChild(card, "packages"); return Array.from({length: list.count}, (_, i) => list.itemAtIndex(i)) }
 function init() { updates.packages = []; updates.error = ""; updates.known = true; updates.busy = false; updates.upgrading = false; updates.calls = []; popup.visible = true }
 function test_both_sources_at_once() {
  updates.packages = make("repo", 3).concat(make("aur", 2)); wait(20);
  const repo = findChild(popup, "updates-repo"), aur = findChild(popup, "updates-aur");
  verify(repo.visible && aur.visible); compare(repo.y, aur.y); compare(repo.height, aur.height); compare(repo.width, aur.width); verify(aur.x >= repo.x + repo.width);
  compare(lines(repo).map(line => findChild(line, "name").text), ["repo0", "repo1", "repo2"]); compare(findChild(aur, "total").text, "2");
  const line = lines(aur)[0]; compare(["older", "same", "changed"].map(name => findChild(line, name).text), ["1.0", "1.", "1"]);
  compare(findChild(popup, "updates-title").text, "5 actualizaciones"); compare(findChild(repo, "packages").interactive && findChild(repo, "packages").contentHeight > findChild(repo, "packages").height, false);
 }
 function test_a_long_list_scrolls_alone() {
  updates.packages = make("repo", 80).concat(make("aur", 2)); wait(20);
  compare(popup.implicitHeight, 580); const repo = findChild(popup, "updates-repo"), aur = findChild(popup, "updates-aur");
  const list = findChild(repo, "packages"); verify(list.contentHeight > list.height); verify(repo.y + repo.height < 580);
  list.positionViewAtEnd(); compare(findChild(aur, "packages").contentY, 0); verify(lines(aur)[1].visible);
 }
 function test_as_tall_as_what_it_shows() {
  updates.packages = make("repo", 1); const one = popup.implicitHeight; updates.packages = make("repo", 5); compare(popup.implicitHeight, one + 4 * 24);
  updates.packages = make("aur", 5); compare(popup.implicitHeight, one + 4 * 24);
 }
 function test_long_names_do_not_step_on_the_version() {
  updates.packages = [{name: "a-really-long-package-name-that-does-not-fit", source: "aur", oldVersion: "19.56994.1-1", newVersion: "20.3155.1-1"},
   {name: "b", source: "aur", oldVersion: "r1.aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa-1", newVersion: "r2.bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb-1"}]; wait(20);
  for (const line of lines(findChild(popup, "updates-aur"))) {
   verify(!findChild(line, "older").visible); verify(line.cut); const name = findChild(line, "name"), version = findChild(line, "changed");
   verify(name.width > 0); verify(name.x + name.width <= version.mapToItem(line, 0, 0).x); verify(version.mapToItem(line, version.width, 0).x <= line.width + 1);
  }
 }
 function test_nothing_pending_and_errors() {
  wait(20); compare(findChild(popup, "updates-title").text, "Todo está al día"); const empty = findChild(findChild(popup, "updates-aur"), "empty");
  verify(empty.visible); compare(empty.text, "none of aur"); verify(!findChild(popup, "updates-error").visible); verify(!findChild(popup, "updates-install").primary);
  const height = popup.implicitHeight; updates.error = "sin red"; wait(20); verify(findChild(popup, "updates-error").visible); verify(popup.implicitHeight > height); compare(findChild(popup, "updates-title").text, "Actualizaciones de Arch Linux");
 }
 function test_buttons() {
  updates.packages = make("repo", 1); wait(20); mouseClick(findChild(popup, "updates-refresh")); mouseClick(findChild(popup, "updates-install")); compare(updates.calls, ["refresh", "upgrade"]);
  updates.busy = true; compare(findChild(popup, "updates-checked").text, "Comprobando…"); mouseClick(findChild(popup, "updates-refresh")); compare(updates.calls.length, 2);
 }
 function test_the_progress_takes_its_place() {
  updates.packages = make("repo", 2); updates.upgrading = true; wait(20); verify(findChild(popup, "upgrade-progress").visible); verify(!findChild(popup, "updates-repo").visible);
  compare(popup.implicitHeight, 580); verify(!findChild(popup, "updates-install").visible);
 }
}
'''


def build(root):
    recorder.build_panel(root)
    for name in ('UpdatesPopup', 'UpdatesSourceCard'):
        shutil.copyfile(ROOT / f'panels/{name}.qml', root / f'panels/{name}.qml')
    (root / 'services').mkdir(exist_ok=True)
    shutil.copyfile(ROOT / 'services/UpdateVersions.js', root / 'services/UpdateVersions.js')
    (root / 'widgets/ControlToolTip.qml').write_text('import QtQuick\nItem { property string text }\n')
    look = root / 'core/Appearance.qml'
    if 'color selection:' not in look.read_text():
        look.write_text(look.read_text().replace('property int barControlHeight', 'property color selection: "gray"; property int barControlHeight'))
    for name, more in (('Theme', 'property color green: "green"; property color orange: "orange"'), ('DesktopStyle', 'property string monoFont: "monospace"')):
        file = root / f'core/{name}.qml'
        text = file.read_text()
        for item in more.split('; '):
            if item.split(':')[0] not in text:
                text = text.replace('QtObject {', 'QtObject { ' + item + ';', 1)
        file.write_text(text)


@unittest.skipUnless(recorder.RUNNER.exists(), 'Qt Quick Test is unavailable')
class UpdatesPopupTests(unittest.TestCase):
    run_qml = audio.RecordingControlTests.run_qml

    def test_panel(self):
        self.run_qml(build, PANEL)


if __name__ == '__main__':
    unittest.main()
