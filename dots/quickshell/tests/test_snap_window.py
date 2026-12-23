import importlib.util
from pathlib import Path
import unittest
import subprocess
from unittest.mock import patch
ROOT=Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location('snap_window',ROOT/'scripts/snap-window.py')
snap=importlib.util.module_from_spec(spec);spec.loader.exec_module(snap)

class NativeMaximizeTests(unittest.TestCase):
    def setUp(self):
        self.window={'address':'0xabc','pid':123,'stableId':'1ab','mapped':True,'hidden':False,'workspace':{'name':'1'},'monitor':1}
        self.request={'address':'0xabc','expectedPid':123,'stableId':427,'monitor':'eDP-1'}
        self.calls=patch.object(snap.subprocess,'check_output',return_value='ok');self.execute=self.calls.start();self.addCleanup(self.calls.stop)
        self.queries=patch.object(snap,'query',side_effect=lambda n:[self.window] if n=='clients' else [{'id':0,'name':'eDP-1'}]);self.queries.start();self.addCleanup(self.queries.stop)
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
