import importlib.util
from pathlib import Path
import unittest
from unittest.mock import patch

ROOT=Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location('workspace_layout',ROOT/'scripts/workspace-layout.py')
layout=importlib.util.module_from_spec(spec);spec.loader.exec_module(layout)

class WorkspaceLayoutTests(unittest.TestCase):
    def setUp(self):
        self.monitor={'id':1,'name':'HDMI-A-1','focused':False,'activeWorkspace':{'id':5,'name':'5'},'specialWorkspace':{'id':0,'name':''}}
        self.request={'mode':'dwindle','monitor':'HDMI-A-1','workspace':'5','workspaceId':5}
        self.queries=patch.object(layout,'query',return_value=[self.monitor]);self.queries.start();self.addCleanup(self.queries.stop)
        self.calls=patch.object(layout.subprocess,'check_output',return_value='ok');self.execute=self.calls.start();self.addCleanup(self.calls.stop)
    def test_each_mode_targets_the_requested_output_without_focus(self):
        for mode in layout.MODES:
            self.assertTrue(layout.apply(dict(self.request,mode=mode))['ok'])
            code=self.execute.call_args.args[0][-1]
            self.assertIn('m.id==1',code);self.assertIn('w.id==5',code);self.assertIn('w.monitor.id==m.id',code)
            self.assertIn('get_active_special_workspace(m.name)',code)
            self.assertIn('.set_layout(w,',code)
            self.assertNotIn('dsp.focus',code)
    def test_stale_workspace_and_monitor_fail_before_dispatch(self):
        for patch_request in [{'workspaceId':8},{'workspace':'6'},{'monitor':'gone'},{'workspaceId':True}]:
            with self.assertRaises(ValueError):layout.apply(self.request|patch_request)
        self.execute.assert_not_called()
    def test_special_space_wins_and_parking_is_never_chosen(self):
        self.monitor['specialWorkspace']={'id':-98,'name':'special:notes'}
        with self.assertRaises(ValueError):layout.apply(self.request)
        self.assertTrue(layout.apply(self.request|{'workspace':'special:notes','workspaceId':-98})['ok'])
        with self.assertRaises(ValueError):layout.apply(self.request|{'workspace':'special:quickshell-dock','workspaceId':-99})
    def test_invalid_modes_and_arbitrary_names(self):
        for mode in ['master; os.exit()',None,'unknown']:
            with self.assertRaises(ValueError):layout.apply(self.request|{'mode':mode})
        name='custom " \\ \n 世界'
        self.monitor['activeWorkspace']={'id':-123,'name':name}
        layout.apply(self.request|{'workspaceId':-123,'workspace':name})
        code=self.execute.call_args.args[0][-1];self.assertNotIn(name,code)
        self.assertIn('\\',layout.lua_string(name))
    def test_named_workspace_uses_its_address_when_ipc_omits_id(self):
        named = {'name': 'K:extra', 'address': 'K:extra'}
        self.monitor['activeWorkspace'] = named
        request = {'mode': 'dwindle', 'monitor': 'HDMI-A-1', 'workspace': named['name'],
                   'workspaceAddress': named['address']}
        self.assertTrue(layout.apply(request)['ok'])
        self.assertIn('w.name==', self.execute.call_args.args[0][-1])
        with self.assertRaises(ValueError):
            layout.apply(request | {'workspaceAddress': 'stale'})
        data = {'monitors': [self.monitor], 'workspaces': [named | {'monitor': 'HDMI-A-1'}],
                'clients': []}
        with patch.object(layout, 'query', side_effect=data.__getitem__):
            self.assertEqual(layout.status(request)['mode'], 'auto')
            answers = {'workspace_layout': 'beside\n', 'widget_space': 'true\n'}
            self.execute.side_effect = lambda command, **_: next(v for k, v in answers.items() if k in command[-1])
            self.assertEqual(layout.status(request)['mode'], 'beside')
            self.assertNotIn(named['name'], ''.join(call.args[0][-1] for call in self.execute.call_args_list[-2:]))
            # Without a widget on that monitor it is the plain floating layout.
            answers['widget_space'] = 'false\n'
            self.assertEqual(layout.status(request)['mode'], 'auto')

    def test_compositor_error_is_reported(self):
        self.execute.return_value='error: stale workspace'
        with self.assertRaises(ValueError):layout.apply(self.request)

    def test_status_reads_native_layout_and_never_dispatches(self):
        def data(name):
            if name=='monitors':return [self.monitor]
            if name=='workspaces':return [{'id':5,'name':'5','monitor':'HDMI-A-1','tiledLayout':'master'}]
            return [{'mapped':True,'floating':False,'workspace':{'name':'5'},'monitor':1}]
        with patch.object(layout,'query',side_effect=data):
            result=layout.apply(self.request|{'action':'status'})
            self.assertEqual(result['mode'],'master')
            self.assertTrue(result['hasTiled'])
        self.execute.assert_not_called()
