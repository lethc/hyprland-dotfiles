import importlib.util
from pathlib import Path
import unittest
import shutil
import subprocess
from unittest.mock import patch
ROOT=Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location('snap_window',ROOT/'scripts/snap-window.py')
snap=importlib.util.module_from_spec(spec);spec.loader.exec_module(snap)

class SnapWindowTests(unittest.TestCase):
    def setUp(self):
        self.window={'address':'0xabc','pid':123,'stableId':'1ab','mapped':True,'hidden':False,'workspace':{'name':'1'},'monitor':1}
        self.request={'address':'0xabc','expectedPid':123,'stableId':427,'monitor':'eDP-1','layout':0,'zone':0}
        self.calls=patch.object(snap.subprocess,'check_output',return_value='ok');self.execute=self.calls.start();self.addCleanup(self.calls.stop)
        self.queries=patch.object(snap,'query',side_effect=lambda n:[self.window] if n=='clients' else [{'id':0,'name':'eDP-1'}]);self.queries.start();self.addCleanup(self.queries.stop)
    def test_explicit_identity_monitor_transfer_and_snap(self):
        self.assertTrue(snap.apply(self.request)['ok'])
        command=self.execute.call_args.args[0][-1]
        for text in ['address:0xabc','w.pid==123','w.stable_id==427','w.monitor.id==1','monitor="eDP-1",follow=false','config.window_geometry','snap(w,m,0,0,0.5,1)']:
            self.assertIn(text,command)
    @unittest.skipUnless(shutil.which('lua'), 'Lua interpreter unavailable')
    def test_real_lua_snap_guard_accepts_both_sdk_identity_formats(self):
        snap.apply(self.request)
        command = self.execute.call_args.args[0][-1]
        for stable, expected in [('427', 1), ('"1ab"', 1), ('"1ac"', 0)]:
            with self.subTest(stable=stable):
                script = f'''local calls=0
local window={{mapped=true,pid=123,stable_id={stable},monitor={{id=1}},workspace={{name="1"}}}}
hl={{get_window=function() return window end,get_monitor=function() return {{id=0}} end,
    dispatch=function() end,exec_scheduled_prop_refresh_immediately=function() end,
    dsp={{window={{move=function() end}},focus=function() end}}}}
package.preload["config.window_geometry"]=function() return {{snap=function() calls=calls+1 end}} end
{command}
assert(calls=={expected},"identity guard skipped or accepted the wrong window")
'''
                result = subprocess.run(['lua', '-'], input=script, text=True, capture_output=True)
                self.assertEqual(result.returncode, 0, result.stderr)

    def test_recycled_identity_is_rejected(self):
        self.window['stableId']='1ac'
        with self.assertRaises(ValueError):snap.apply(self.request)
        self.execute.assert_not_called()
    def test_pid_change_is_rejected(self):
        self.window['pid']=124
        with self.assertRaises(ValueError):snap.apply(self.request)
        self.execute.assert_not_called()
    def test_parking_is_rejected(self):
        self.window['workspace']['name']='special:quickshell-dock'
        with self.assertRaises(ValueError):snap.apply(self.request)
        self.execute.assert_not_called()
    def test_unknown_monitor_and_zone_are_rejected(self):
        with self.assertRaises(ValueError):snap.apply(dict(self.request,monitor='gone'))
        with self.assertRaises(ValueError):snap.apply(dict(self.request,zone=True))
        with self.assertRaises(ValueError):snap.apply(dict(self.request,layout=-1))
        self.execute.assert_not_called()
    def test_hidden_or_closed_window_is_rejected(self):
        self.window['hidden']=True
        with self.assertRaises(ValueError):snap.apply(self.request)
        self.execute.assert_not_called()

class NativeMaximizeTests(unittest.TestCase):
    setUp = SnapWindowTests.setUp
    def test_native_maximize_uses_own_monitor_and_guarded_identity(self):
        for action,wanted in [('maximize',',true'),('unmaximize',''),('toggle-maximize','')]:
            self.assertTrue(snap.apply(dict(self.request, action=action))['ok'])
            code=self.execute.call_args.args[0][-1]
            for text in ['address:0xabc','w.pid==123','w.stable_id==427','w.monitor.id==1','w.workspace.name=="1"',f'.maximize(w{wanted})']:
                self.assertIn(text,code)
            self.assertNotIn('hl.dsp.focus',code)
            self.assertNotIn('monitor="eDP-1"',code)

    def test_native_maximize_rejects_stale_or_parked_windows(self):
        for change in [{'pid':124},{'stableId':'1ac'},{'mapped':False},{'hidden':True},{'workspace':{'name':'special:quickshell-dock'}}]:
            saved=dict(self.window)
            self.window.update(change)
            with self.subTest(change=change),self.assertRaises(ValueError):
                snap.apply(dict(self.request, action='maximize'))
            self.execute.assert_not_called()
            self.window.clear();self.window.update(saved)
