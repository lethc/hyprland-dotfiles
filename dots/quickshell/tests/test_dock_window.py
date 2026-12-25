"""Run with: python -m unittest discover -s tests -p 'test_dock*.py'."""
import importlib.util
from pathlib import Path
import unittest
import shutil
import subprocess
from unittest.mock import patch

spec = importlib.util.spec_from_file_location("dock_window", Path(__file__).parents[1] / "scripts/dock-window.py")
dock = importlib.util.module_from_spec(spec)
spec.loader.exec_module(dock)


class DockWindowTests(unittest.TestCase):
    def window(self, **extra):
        return {"address": "0xabc", "pid": 123, "class": "test", "workspace": {"name": "2"}, "mapped": True} | extra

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

    def test_swap_dispatches_to_both_explicit_windows(self):
        windows = [self.window(stableId="1ab"), self.window(address="0xdef", pid=456, stableId="1ac")]
        request = {"action": "swap", "address": "abc", "expectedPid": 123, "expectedStableId": 427,
                   "expectedWorkspace": "2", "targetAddress": "def", "targetPid": 456, "targetStableId": 428}
        with patch.object(dock, "query", return_value=windows), patch.object(dock, "hypr", return_value="ok") as run:
            self.assertTrue(dock.act(request)["ok"])
            command = run.call_args.args[1]
        self.assertIn('hl.dsp.window.swap({ window = "address:0xabc", target = "address:0xdef" })', command)
        self.assertIn('w.pid == 123 and (w.stable_id == 427', command)
        self.assertIn('other.pid == 456 and (other.stable_id == 428', command)
        self.assertIn('w.workspace.name == "2" and other.workspace.name == "2"', command)

    def test_swap_rejects_stale_identity_or_different_workspace(self):
        request = {"action": "swap", "address": "abc", "expectedPid": 123, "expectedWorkspace": "2",
                   "targetAddress": "def", "targetPid": 456, "targetStableId": 428}
        invalid = [
            self.window(address="0xdef", pid=456, stableId="1ad"),
            self.window(address="0xdef", pid=456, stableId="1ac", workspace={"name": "3"}),
        ]
        for other in invalid:
            with self.subTest(other=other), patch.object(dock, "query", return_value=[self.window(), other]), patch.object(dock, "hypr") as run:
                with self.assertRaises(ValueError):
                    dock.act(request)
                run.assert_not_called()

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
            self.assertIn('pcall(hl.timer,cleanup,{timeout=1800,type="oneshot"})', code)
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
                self.assertIn('w.pid == 123 and (w.stable_id == 427', code)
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

    def test_minimize_saves_exact_geometry_and_monitor_origin(self):
        window=self.window(at=[1270,1205],size=[900,540],floating=True,monitor=0,stableId="1ab",tags=["geometry-free-floating"],fullscreenClient=1)
        def query(name):
            return [window] if name=="clients" else [{"id":0,"name":"eDP-1","x":1120,"y":1080}]
        with patch.object(dock,"query",side_effect=query),patch.object(dock,"hypr"),patch.object(dock,"wait_workspace"):
            record=dock.act({"action":"minimize","address":"abc"})["record"]
        self.assertEqual(record["stableId"],"1ab")
        self.assertEqual(record["geometry"],{"at":[1270,1205],"size":[900,540],"floating":True,"freeFloating":True,"fullscreen":0,"fullscreenClient":1,"monitorName":"eDP-1","monitorOrigin":[1120,1080]})

    @unittest.skipUnless(shutil.which('lua'), 'Lua interpreter unavailable')
    def test_real_lua_dock_guard_accepts_hex_ids_without_accepting_recycled_windows(self):
        with patch.object(dock, "hypr") as run:
            dock.guarded(self.window(stableId="1ab"), lambda selector: "called=true")
        command = run.call_args.args[1]
        for stable, expected in [('427', 'true'), ('"1ab"', 'true'), ('"1ac"', 'false')]:
            with self.subTest(stable=stable):
                script = f'''local called=false
hl={{get_window=function() return {{pid=123,stable_id={stable}}} end}}
{command}
assert(called=={expected},"dock identity mismatch")
'''
                result = subprocess.run(['lua', '-'], input=script, text=True, capture_output=True)
                self.assertEqual(result.returncode, 0, result.stderr)

    def test_restore_applies_saved_geometry_after_move_before_focus(self):
        window=self.window(workspace={"name":dock.PARKING_WORKSPACE},stableId="1ab")
        record={"pid":123,"stableId":"1ab","workspace":"2","geometry":{"at":[1270,1205],"size":[900,540],"monitorOrigin":[1120,1080],"floating":True,"freeFloating":True,"fullscreen":0,"fullscreenClient":1}}
        with patch.object(dock,"query",return_value=[window]),patch.object(dock,"hypr") as run,patch.object(dock,"wait_workspace"):
            dock.act({"action":"restore","address":"abc","record":record})
        code=run.call_args.args[1]
        self.assertIn('restore_dock(w,1270,1205,900,540,1120,1080,true,true)',code)
        self.assertLess(code.index('hl.dsp.window.move'),code.index('restore_dock'))
        self.assertLess(code.index('restore_dock'),code.index('hl.dsp.focus'))
        self.assertIn('internal=0,client=1',code)

    def test_animated_restore_hides_every_opacity_state_before_moving(self):
        window=self.window(workspace={"name":dock.PARKING_WORKSPACE},stableId="1ab",at=[30,60],size=[600,400],monitor=0,floating=True)
        with patch.object(dock,"query",return_value=[window]),patch.object(dock,"hypr") as run,patch.object(dock,"wait_workspace"):
            dock.act({"action":"restore","address":"abc","expectedPid":123,"animated":True,"record":{"pid":123,"workspace":"2"}})
        code=run.call_args.args[1]
        sync='hl.plugin.quickshell_snap.sync_dock_visuals("0xabc",123,427)'
        self.assertIn('opacity="0 override 0 override 0 override"',code)
        self.assertIn('no_blur=true,no_shadow=true',code)
        before_cleanup=code[:code.index('local function cleanup')]
        self.assertIn(sync,before_cleanup)
        operation=code[code.index('local ok,err=pcall(function()'):]
        self.assertLess(operation.index('hl.dsp.focus'),operation.index(sync))
        self.assertNotIn('set_prop',code)
        self.assertNotIn('hl.config',code)

    def test_animation_handoff_uses_only_the_claimed_monitor(self):
        window = self.window(stableId="1ab")
        with patch.object(dock, "query", return_value=[window]), patch.object(dock, "hypr") as run, patch.object(dock, "wait_workspace"):
            dock.act({"action":"minimize", "address":"abc", "expectedPid":123,
                      "animated":True, "animationOutput":"HDMI-A-1"})
        code = run.call_args.args[1]
        self.assertIn('sync_dock_visuals("0xabc",123,427,false,"HDMI-A-1")', code)
        self.assertNotIn('eDP-1', code)
        for output in [None, 123, "bad\noutput"]:
            with self.assertRaises(ValueError):
                dock.effect_operation(window, "", "abc", output)

    def test_restore_rejects_bad_geometry_or_reused_identity(self):
        window=self.window(workspace={"name":dock.PARKING_WORKSPACE},stableId="1ab")
        geometry={"at":[10,20],"size":[600,400],"monitorOrigin":[0,0],"floating":True,"freeFloating":False}
        for change in [{"stableId":"1ac"},{"geometry":dict(geometry,size=[-1,20])},{"geometry":dict(geometry,at=[float("nan"),20])},{"geometry":dict(geometry,fullscreen=8)}]:
            record=dict({"pid":123,"stableId":"1ab","workspace":"2","geometry":geometry},**change)
            with self.subTest(change=change),patch.object(dock,"query",return_value=[window]),patch.object(dock,"hypr") as run:
                with self.assertRaises(ValueError):dock.act({"action":"restore","address":"abc","record":record})
                run.assert_not_called()

    def test_animation_cleanup_checks_the_generation_and_stable_identity(self):
        with patch.object(dock,"query",return_value=[self.window(stableId="1ab")]),patch.object(dock,"hypr") as run:
            dock.act({"action":"finishAnimation","address":"abc","expectedPid":123,"expectedStableId":427,"effectId":"123abc"})
        code=run.call_args.args[1]
        self.assertIn('w.pid == 123 and (w.stable_id == 427',code)
        self.assertIn('effect.id=="123abc"',code)
        self.assertIn('tag="-quickshell-dock-genie"',code)
        self.assertLess(code.index('tag="-quickshell-dock-genie"'),code.index('sync_dock_visuals'))
        self.assertNotIn('window.move',code)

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
