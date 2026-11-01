"""Run the real assistant continuation methods with a controlled worker lifecycle."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path('/usr/lib/qt6/bin/qmltestrunner')

class SnapAutoCompleteTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test unavailable')
    def test_all_layouts_and_serialized_continuation(self):
        source = (ROOT/'services/SnapState.qml').read_text()
        continuation = source[source.index('    readonly property var automaticPlacement:'):source.index('    property point cursor:')]
        methods = source[source.index('    function openAssist('):source.index('    function startNativeRequest(')]
        catalog = json.loads((ROOT/'assets/SnapLayouts.json').read_text())['layouts']
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            shutil.copyfile(ROOT/'panels/SnapAssistLogic.js', root/'Assist.js')
            fixture = '''import QtQuick
import QtTest
import "Assist.js" as Assist
TestCase {
 id:test;name:"AutomaticSnapCompletion";when:windowShown
 property var catalog: CATALOG
 QtObject {id:worker;property bool running:false}
 Item {
  id:state
  property bool busy:worker.running
  property bool shown:false
  property var drag:null
  property string error:""
  property string monitorName:""
  property var assist:null
  property int activeSlot:0
  property int serial:1
  property var pending:null
  readonly property var candidates:assist?.candidates || []
  readonly property var zones:assist?Assist.remaining(assist.anchorRect,assist.baseZones,assist.fixed):[]
  CONTINUATION
  METHODS
 }
 function context(zones,fixed,candidates){return {monitor:"HDMI-A-1",anchor:{address:"0xaaa"},anchorRect:zones[0],baseZones:zones,fixed:fixed,candidates:candidates};}
 function init(){state.assist=null;worker.running=false;state.pending=null;state.error="";state.drag=null;state.shown=false;wait(1);}
 function test_every_layout_only_completes_the_unambiguous_last_slot(){
  for(const layout of catalog){
   const zones=layout.zones;
   if(zones.length<2)continue;
   const fixed=zones.slice(1,-1).map((rect,i)=>({address:"0xf"+i,rect:rect}));
   const candidate={address:"0xbbb",stableId:12};
   compare(Assist.automaticPlacement(context(zones,fixed,[candidate])),{window:candidate,rect:zones[zones.length-1]});
   compare(Assist.automaticPlacement(context(zones,fixed,[candidate,{address:"0xccc"}])),null);
   compare(Assist.automaticPlacement(context(zones,fixed,[])),null);
   if(zones.length>2)compare(Assist.automaticPlacement(context(zones,[],[candidate])),null);
  }
 }
 function test_continues_when_previous_worker_exits_without_duplicate_requests(){
  const zones=[[0,0,.5,1],[.5,0,.5,1]],candidate={address:"0xbbb",stableId:12};
  worker.running=true;state.openAssist(context(zones,[],[candidate]));wait(1);compare(state.pending,null);
  worker.running=false;tryVerify(()=>state.pending!==null);verify(worker.running);
  compare(state.pending.action,"assist");compare(state.pending.placements[0].rect,zones[1]);compare(state.pending.serial,state.serial);
  const pending=state.pending;state.completeLastWindow();compare(state.pending,pending);
  state.openAssist(context(zones,[{address:candidate.address,rect:zones[1]}],[]));worker.running=false;wait(1);compare(state.assist,null);
 }
 function test_cancellation_and_errors_do_not_start_or_retry_automatic_moves(){
  const zones=[[0,0,.5,1],[.5,0,.5,1]],c=context(zones,[],[{address:"0xbbb",stableId:12}]);
  state.openAssist(c);state.dismissAssist();wait(1);compare(state.pending,null);
  state.openAssist(c);state.error="Window closed";wait(1);compare(state.pending,null);
  worker.running=true;worker.running=false;wait(1);compare(state.pending,null);
 }
 function test_closing_an_extra_candidate_can_make_the_last_choice_unambiguous(){
  const zones=[[0,0,.5,1],[.5,0,.5,1]];
  state.openAssist(context(zones,[],[{address:"0xbbb",stableId:12},{address:"0xccc",stableId:13}]));wait(1);compare(state.pending,null);
  state.removeCandidate("0xccc");tryVerify(()=>state.pending!==null);compare(state.pending.placements[0].address,"0xbbb");
 }
}
'''.replace('CATALOG', json.dumps(catalog)).replace('CONTINUATION', continuation).replace('METHODS', methods)
            (root/'tst_auto.qml').write_text(fixture)
            result = subprocess.run([str(RUNNER),'-input',str(root/'tst_auto.qml')],env={**os.environ,'QT_QPA_PLATFORM':'offscreen'},capture_output=True,text=True,timeout=20)
            self.assertEqual(result.returncode,0,result.stdout+result.stderr)
