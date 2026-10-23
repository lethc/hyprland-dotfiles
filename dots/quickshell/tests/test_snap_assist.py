import copy
import importlib.util
from pathlib import Path
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('snap_assist', ROOT/'scripts/snap-window.py')
snap = importlib.util.module_from_spec(spec)
spec.loader.exec_module(snap)


def client(address, pid, stable, workspace='2', monitor=1, history=0):
    return dict(address=address, pid=pid, stableId=stable, mapped=True, hidden=False,
                pinned=False, acceptsInput=True, workspace={'name': workspace}, monitor=monitor,
                at=[969, 73], size=[945, 998], title='Document '+address, **{'class': 'test-app', 'focusHistoryID': history})


class SnapAssistTests(unittest.TestCase):
    def setUp(self):
        self.anchor = client('0xaaa', 101, 'aaa')
        self.b = client('0xbbb', 102, 'bbb', history=2)
        self.c = client('0xccc', 103, 'ccc', history=4)
        self.clients = [self.anchor, self.b, self.c, client('0xddd',104,'ddd',workspace='3'),
                        client('0xeee',105,'eee',monitor=0), client('0xfff',106,'fff',workspace='special:quickshell-dock')]
        self.monitor = {'id': 1, 'name': 'HDMI-A-1'}
        self.request = dict(action='inspect', address='0xaaa', expectedPid=101, stableId=0xaaa, monitor='HDMI-A-1', layout=0, zone=1)
        query = patch.object(snap, 'query', side_effect=lambda name: self.clients if name=='clients' else [self.monitor])
        query.start(); self.addCleanup(query.stop)
        sleep = patch.object(snap.time, 'sleep')
        sleep.start(); self.addCleanup(sleep.stop)
        output = patch.object(snap.subprocess, 'check_output', return_value='ok')
        self.execute = output.start(); self.addCleanup(output.stop)

    def request_complete(self):
        context = snap.apply(self.request)['context']
        placements = [dict(context['candidates'][0], rect=[0,0,.5,.5]), dict(context['candidates'][1], rect=[0,.5,.5,.5])]
        return dict(action='assist', context=copy.deepcopy(context), placements=placements)

    def test_suggestions_only_include_same_workspace_and_monitor(self):
        context = snap.apply(self.request)['context']
        self.assertEqual([w['address'] for w in context['candidates']], ['0xbbb','0xccc'])
        self.assertEqual(context['anchorRect'], [.5,0,.5,1])
        self.execute.assert_not_called()

    def test_no_assistant_for_full_area_or_no_other_windows(self):
        self.assertIsNone(snap.apply(dict(self.request,layout=5,zone=0))['context'])
        self.clients = [self.anchor]
        self.assertIsNone(snap.apply(self.request)['context'])

    def test_all_guards_run_before_any_move_and_anchor_is_not_resized(self):
        result = snap.apply(self.request_complete())
        self.assertEqual(result['placed'], 2)
        code = self.execute.call_args.args[0][-1]
        self.assertLess(code.rfind('assert('), code.find('.snap('))
        self.assertNotIn('.snap(anchor',code)
        self.assertIn('anchor.at.x',code)
        self.assertIn('w0.stable_id==3003',code)
        self.assertIn('.snap(targets[1],m,0,0,0.5,0.5)',code)
        self.assertIn('.snap(targets[2],m,0,0.5,0.5,0.5)',code)

    def test_stale_identity_prevents_entire_batch(self):
        request = self.request_complete()
        self.c['pid'] += 1
        with self.assertRaises(ValueError): snap.apply(request)
        self.execute.assert_not_called()

    def test_other_monitor_workspace_or_pinning_prevents_batch(self):
        request = self.request_complete()
        for field,value in [('monitor',0),('workspace',{'name':'3'}),('pinned',True)]:
            previous = self.b[field]
            self.b[field] = value
            with self.assertRaises(ValueError): snap.apply(request)
            self.b[field] = previous
        self.execute.assert_not_called()

    def test_anchor_move_or_close_prevents_batch(self):
        request = self.request_complete()
        self.anchor['at'] = [1000, 100]
        with self.assertRaises(ValueError): snap.apply(request)
        self.clients.remove(self.anchor)
        with self.assertRaises(ValueError): snap.apply(request)
        self.execute.assert_not_called()

    def test_overlap_duplicate_and_invalid_rectangles_rejected(self):
        original = self.request_complete()
        for rect in [[.4,0,.6,1], [-.1,0,.5,1], [0,0,float('nan'),1], [0,0,True,1], [0,0,0,1]]:
            request = copy.deepcopy(original)
            request['placements'][0]['rect'] = rect
            with self.assertRaises(ValueError): snap.apply(request)
        request = copy.deepcopy(original)
        request['placements'][1] = request['placements'][0]
        with self.assertRaises(ValueError): snap.apply(request)
        self.execute.assert_not_called()

    def test_each_click_places_only_one_and_returns_unplaced_candidates(self):
        context = snap.apply(dict(self.request, layout=4, zone=1))['context']
        result = snap.apply(dict(action='assist', context=context,
                                placements=[dict(context['candidates'][0], rect=[0,0,.5,.5])]))
        self.assertEqual(result['placed'], 1)
        self.assertEqual([w['address'] for w in result['context']['candidates']], ['0xccc'])
        self.assertEqual([w['address'] for w in result['context']['fixed']], ['0xbbb'])
        code = self.execute.call_args.args[0][-1]
        self.assertEqual(code.count('.snap('), 1)
        self.assertNotIn('address:0xccc', code)
        self.execute.reset_mock()
        next_result = snap.apply(dict(action='assist', context=result['context'],
                                     placements=[dict(context['candidates'][1], rect=[0,.5,.5,.5])]))
        code = self.execute.call_args.args[0][-1]
        self.assertEqual(code.count('.snap('), 1)
        self.assertIn('fixed0.stable_id==3003', code)
        self.assertLess(code.rfind('assert('), code.find('.snap('))
        self.assertNotIn('.snap(fixed', code)
        self.assertEqual(len(next_result['context']['fixed']), 2)
        self.assertEqual(next_result['context']['candidates'], [])

    def test_already_placed_window_is_guarded_between_clicks(self):
        context = snap.apply(dict(self.request, layout=4, zone=1))['context']
        result = snap.apply(dict(action='assist', context=context,
                                placements=[dict(context['candidates'][0], rect=[0,0,.5,.5])]))
        self.execute.reset_mock()
        request = dict(action='assist', context=result['context'],
                       placements=[dict(context['candidates'][1], rect=[0,.5,.5,.5])])
        for field,value in [('at',[12,34]),('size',[123,234]),('monitor',0),('workspace',{'name':'3'}),('pid',999)]:
            previous = self.b[field]
            self.b[field] = value
            with self.assertRaises(ValueError): snap.apply(request)
            self.b[field] = previous
        self.clients.remove(self.b)
        with self.assertRaises(ValueError): snap.apply(request)
        self.execute.assert_not_called()

    def test_a_filled_zone_cannot_be_selected_again(self):
        context = snap.apply(dict(self.request, layout=4, zone=1))['context']
        result = snap.apply(dict(action='assist', context=context,
                                placements=[dict(context['candidates'][0], rect=[0,0,.5,.5])]))
        self.execute.reset_mock()
        with self.assertRaises(ValueError):
            snap.apply(dict(action='assist', context=result['context'],
                            placements=[dict(context['candidates'][1], rect=[0,0,.5,.5])]))
        self.execute.assert_not_called()
