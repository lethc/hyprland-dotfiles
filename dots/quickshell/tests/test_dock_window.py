"""Run with: python -m unittest discover -s tests -p 'test_dock*.py'."""
import importlib.util
from pathlib import Path
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location("dock_window", Path(__file__).parents[1] / "scripts/dock-window.py")
dock = importlib.util.module_from_spec(spec)
spec.loader.exec_module(dock)


class DockWindowTests(unittest.TestCase):
    def window(self, **extra):
        return {"address": "0xabc", "pid": 123, "class": "test", "workspace": {"name": "2"}, "mapped": True, **extra}

    def test_rejects_injected_address_before_dispatch(self):
        with patch.object(dock, "hypr") as run:
            with self.assertRaises(ValueError):
                dock.act({"action": "minimize", "address": 'abc\"); os.exit(); --'})
            run.assert_not_called()

    def test_does_not_reuse_stale_window_identity(self):
        with patch.object(dock, "query", return_value=[self.window()]), patch.object(dock, "guarded") as move:
            with self.assertRaises(ValueError):
                dock.act({"action": "minimize", "address": "abc", "expectedPid": 999})
            move.assert_not_called()

    def test_minimize_is_silent_and_remembers_original_workspace(self):
        with patch.object(dock, "query", return_value=[self.window()]), patch.object(dock, "hypr") as run, patch.object(dock, "wait_workspace"):
            result = dock.act({"action": "minimize", "address": "abc"})
            command = run.call_args.args[1]
            self.assertIn('address:0xabc', command)
            self.assertIn('w.pid == 123', command)
            self.assertIn('workspace = "special:quickshell-dock", follow = false', command)
            self.assertEqual(result["record"]["workspace"], "2")

    def test_animated_minimize_suppresses_only_its_native_fade_and_cleans_tag(self):
        with patch.object(dock, "query", return_value=[self.window()]), patch.object(dock, "hypr") as run, patch.object(dock, "wait_workspace"):
            dock.act({"action": "minimize", "address": "abc", "expectedPid": 123, "animated": True})
            code = run.call_args.args[1]
            self.assertIn('no_anim=true', code)
            self.assertIn('tag="+quickshell-dock-genie"', code)
            self.assertIn('tag="-quickshell-dock-genie"', code)
            self.assertIn('target.pid==123', code)
            self.assertIn('pcall(hl.timer,cleanup,{timeout=1200,type="oneshot"})', code)
            self.assertIn('if not ok then cleanup();error(err)', code)
            self.assertNotIn('set_prop', code)

    def test_native_minimize_checks_stable_identity_again_in_lua(self):
        window = self.window(stableId="1ab")
        with patch.object(dock, "query", return_value=[window]), patch.object(dock, "hypr") as run, patch.object(dock, "wait_workspace"):
            result = dock.act({"action": "minimize", "address": "0xabc", "expectedPid": 123, "expectedStableId": 427})
        self.assertEqual(result["record"]["workspace"], "2")
        self.assertIn("w.stable_id == 427", run.call_args.args[1])
        self.assertIn('workspace = "special:quickshell-dock", follow = false', run.call_args.args[1])

    def test_native_minimize_rejects_recycled_same_process_address(self):
        with patch.object(dock, "query", return_value=[self.window(stableId="1ac")]), patch.object(dock, "guarded") as move:
            for invalid in [427, True, "428", -1]:
                with self.subTest(stable=invalid), self.assertRaises(ValueError):
                    dock.act({"action": "minimize", "address": "0xabc", "expectedPid": 123, "expectedStableId": invalid})
        move.assert_not_called()

    def test_restores_to_named_workspace_and_restores_pin(self):
        window = self.window(workspace={"name": dock.PARKING_WORKSPACE})
        with patch.object(dock, "query", return_value=[window]), patch.object(dock, "hypr") as run, patch.object(dock, "wait_workspace"):
            dock.act({"action": "restore", "address": "abc", "record": {"pid": 123, "workspace": "K:extra", "pinned": True}})
            command = run.call_args.args[1]
            self.assertIn('workspace = "name:K:extra", follow = true', command)
            self.assertIn('action = "set"', command)
            self.assertIn('hl.dsp.focus', command)
            self.assertIn('hl.dsp.window.alter_zorder({ window = "address:0xabc", mode = "top" })', command)
            self.assertLess(command.index('hl.dsp.window.move'), command.index('hl.dsp.focus'))

    def test_activation_focuses_then_raises_the_explicit_floating_window(self):
        for floating in (True, False):
            with self.subTest(floating=floating), patch.object(dock, "query", return_value=[self.window(floating=floating, stableId="1ab")]), patch.object(dock, "hypr") as run:
                dock.act({"action": "activate", "address": "abc", "expectedPid": 123})
                code = run.call_args.args[1]
                self.assertIn('w.pid == 123 and w.stable_id == 427', code)
                self.assertIn('hl.dsp.focus({ window = "address:0xabc" })', code)
                self.assertIn('if w.floating then hl.dispatch(hl.dsp.window.alter_zorder({ window = "address:0xabc", mode = "top" })) end', code)
                self.assertLess(code.index('hl.dsp.focus'), code.index('hl.dsp.window.alter_zorder'))
                self.assertNotIn('hl.dsp.window.move', code)
                self.assertNotIn('hl.dsp.window.resize', code)

    def test_activation_rejects_stale_and_minimized_targets_without_raising(self):
        for window in (self.window(pid=999), self.window(workspace={"name": dock.PARKING_WORKSPACE})):
            with self.subTest(window=window), patch.object(dock, "query", return_value=[window]), patch.object(dock, "hypr") as run:
                with self.assertRaises(ValueError):
                    dock.act({"action": "activate", "address": "abc", "expectedPid": 123})
                run.assert_not_called()

    def test_double_minimize_does_not_overwrite_saved_origin(self):
        with patch.object(dock, "query", return_value=[self.window(workspace={"name": dock.PARKING_WORKSPACE})]), patch.object(dock, "guarded") as move:
            result = dock.act({"action": "minimize", "address": "abc"})
            self.assertIsNone(result["record"])
            move.assert_not_called()

    def test_workspace_names_are_quoted_and_controls_rejected(self):
        self.assertEqual(dock.workspace_selector('work"; os.exit()'), '"name:work\\\"; os.exit()"')
        with self.assertRaises(ValueError):
            dock.workspace_selector("work\n1")


    def test_move_between_workspaces_is_silent_and_identity_guarded(self):
        with patch.object(dock, "query", return_value=[self.window()]), patch.object(dock, "hypr") as run, patch.object(dock, "wait_workspace") as wait:
            result = dock.act({"action": "move", "address": "abc", "expectedPid": 123, "expectedWorkspace": "2", "workspace": "10"})
        command = run.call_args.args[1]
        self.assertIn('address:0xabc', command)
        self.assertIn('w.pid == 123', command)
        self.assertIn('w.workspace.name == "2"', command)
        self.assertIn('workspace = 10, follow = false', command)
        self.assertNotIn('hl.dsp.focus', command)
        self.assertNotIn('fullscreen', command)
        wait.assert_called_once_with('0xabc', '10', 123)
        self.assertEqual(result['workspace'], '10')

    def test_move_requires_pid_before_any_ipc(self):
        with patch.object(dock, 'hypr') as run:
            for invalid in [None, 0, -1, True, '123']:
                with self.subTest(pid=invalid), self.assertRaises(ValueError):
                    dock.act({'action': 'move', 'address': 'abc', 'expectedPid': invalid, 'expectedWorkspace': '2', 'workspace': '3'})
        run.assert_not_called()

    def test_move_rejects_changed_origin(self):
        with patch.object(dock, 'query', return_value=[self.window()]), patch.object(dock, 'guarded') as move:
            with self.assertRaises(ValueError):
                dock.act({'action': 'move', 'address': 'abc', 'expectedPid': 123, 'expectedWorkspace': '1', 'workspace': '3'})
        move.assert_not_called()

    def test_move_keeps_dock_parking_private(self):
        for source, destination in [('2', dock.PARKING_WORKSPACE), (dock.PARKING_WORKSPACE, '2')]:
            with self.subTest(source=source), patch.object(dock, 'query', return_value=[self.window(workspace={'name': source})]), patch.object(dock, 'guarded') as move:
                with self.assertRaises(ValueError):
                    dock.act({'action': 'move', 'address': 'abc', 'expectedPid': 123, 'expectedWorkspace': source, 'workspace': destination})
                move.assert_not_called()

    def test_move_same_workspace_is_noop(self):
        with patch.object(dock, 'query', return_value=[self.window()]), patch.object(dock, 'guarded') as move:
            dock.act({'action': 'move', 'address': 'abc', 'expectedPid': 123, 'expectedWorkspace': '2', 'workspace': '2'})
        move.assert_not_called()

    def test_move_supports_named_workspaces_with_quotes(self):
        destination = 'work"; os.exit()'
        with patch.object(dock, 'query', return_value=[self.window()]), patch.object(dock, 'hypr') as run, patch.object(dock, 'wait_workspace'):
            dock.act({'action': 'move', 'address': 'abc', 'expectedPid': 123, 'expectedWorkspace': '2', 'workspace': destination})
        self.assertIn('workspace = "name:work\\\"; os.exit()", follow = false', run.call_args.args[1])

    def test_move_confirmation_rejects_address_reuse(self):
        with patch.object(dock, 'query', return_value=[self.window(pid=999, workspace={'name': '3'})]):
            with self.assertRaises(ValueError):
                dock.wait_workspace('0xabc', '3', 123)


if __name__ == "__main__":
    unittest.main()
