"""The focus timer service: what it keeps, sends to TickTick and announces, with stand-ins."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

from tests.test_desktop_monitors import MODULES, ROOT, RUNNER

TEST = r'''import QtQuick
import QtTest
import "services"
TestCase {
    id: test
    name: "FocusState"
    property var service: null
    Component { id: maker; FocusState {} }

    function init() { service = maker.createObject(test); part("saved").loadFailed(2); }
    function cleanup() { service.destroy(); }
    // The stand-ins: the file, and the process that runs a command.
    function part(name) {
        for (const item of service.data) {
            if (name === "saved" && item.saved !== undefined) return item;
            if (item.command && item.command.includes(name)) return item;
        }
        return null;
    }
    function away(minutes) {
        const t = service.timer, ms = minutes * 60000;
        service.timer = Object.assign({}, t, {startedAt: t.startedAt - ms, endsAt: t.endsAt - ms});
        service.check();
    }
    function answer(process, value) {
        process.stdout.text = JSON.stringify(value);
        process.stdout.streamFinished();
        process.running = false;
        process.exited(0, 0);
        wait(10);
    }
    function test_a_finished_session_is_sent_once() {
        service.begin({id: "t1", title: "Leer", projectId: "p"});
        verify(service.active && service.digits === "25:00");
        away(25.5);
        compare(service.phase, "rest");
        compare(service.seconds, 1500);
        const sender = part("focused");
        verify(sender.running);
        const sent = JSON.parse(sender.command[3]);
        compare([sent.taskId, sent.end - sent.start, sent.pause], ["t1", 25 * 60000, 0]);
        answer(sender, {ok: true});
        verify(service.records[0].saved && !sender.running);
        // It was announced, and it is in the file.
        verify(part("notify-send").command.includes("Session finished"));
        compare(JSON.parse(part("saved").saved).timer.phase, "rest");
        away(6);
        compare([service.phase, service.timer.round, service.task.id], ["idle", 2, "t1"]);
        verify(part("notify-send").command.includes("start=Start session 2"));
    }
    function test_one_that_fails_waits_and_still_counts() {
        service.begin();
        away(25.5);
        const sender = part("focused");
        answer(sender, {ok: false, error: "x"});
        compare([service.records[0].saved, service.records[0].tries, sender.running, service.error], [false, 1, false, "x"]);
        compare(service.seconds, 1500);
        sender.failed = [];
        service.refresh();
        verify(sender.running);
    }
    function test_short_ones_and_those_not_kept_stay_here() {
        service.begin();
        away(3);
        service.stop();
        compare(service.records.length, 0);
        service.options = {save: false};
        service.begin();
        away(10);
        service.stop();
        compare(service.seconds, 600);
        verify(!part("focused"));
        // Turning it on later does not send the earlier ones.
        service.options = {};
        verify(!part("focused"));
    }
    function test_pause_and_restart() {
        service.begin();
        service.toggle();
        verify(service.paused);
        const file = part("saved").saved;
        const other = maker.createObject(test);
        for (const item of other.data) if (item.saved !== undefined) { item.saved = file; item.loaded(); }
        verify(other.paused && other.phase === "work");
        compare(other.timer.endsAt, service.timer.endsAt);
        other.destroy();
    }
    function test_today_comes_from_ticktick() {
        service.wanted = true;
        const reader = part("focus");
        verify(reader.running);
        answer(reader, {ok: true, seconds: 3000, sessions: 2, today: service.today});
        compare(service.seconds, 3000);
    }
}
'''


class FocusStateTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test unavailable')
    def test_service(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for folder in ('Quickshell', 'Quickshell/Io'):
                target = root / 'imports' / folder
                target.mkdir(parents=True, exist_ok=True)
                lines = ['module ' + folder.replace('/', '.')]
                for name, body in MODULES[folder].items():
                    single = name.startswith('!')
                    name = name.lstrip('!')
                    (target / f'{name}.qml').write_text(('pragma Singleton\n' if single else '') + 'import QtQuick\nQtObject{'
                                                        + ('' if single else 'default property list<QtObject> data;') + body + '}')
                    lines.append(f"{'singleton ' if single else ''}{name} 1.0 {name}.qml")
                (target / 'qmldir').write_text('\n'.join(lines) + '\n')
            for folder in ('core', 'services'):
                (root / folder).mkdir()
            for name in ('FocusState.qml', 'FocusTimer.js', 'TickTickAgenda.js'):
                shutil.copyfile(ROOT / 'services' / name, root / 'services' / name)
            (root / 'core/Language.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject{function tr(es,en){return en}}')
            (root / 'core/Paths.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject{property string focusState:"";function script(n){return n}}')
            (root / 'core/qmldir').write_text('singleton Language 1.0 Language.qml\nsingleton Paths 1.0 Paths.qml\n')
            (root / 'tst_focus.qml').write_text(TEST)
            result = subprocess.run([str(RUNNER), '-import', str(root / 'imports'), '-input', str(root / 'tst_focus.qml')],
                                    env={**os.environ, 'QT_QPA_PLATFORM': 'offscreen'},
                                    capture_output=True, text=True, timeout=60)
            self.assertEqual(result.returncode, 0, result.stdout[-6000:] + result.stderr[-3000:])


if __name__ == '__main__':
    unittest.main()
