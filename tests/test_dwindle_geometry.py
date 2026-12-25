"""Exercise Snap-to-BSP reconstruction against the actual layout catalogue."""
import json
from pathlib import Path
import subprocess
import unittest

ROOT = Path(__file__).resolve().parents[1]
def lua(value):
    if isinstance(value,list):return '{'+','.join(lua(v) for v in value)+'}'
    if isinstance(value,dict):return '{'+','.join(k+'='+lua(v) for k,v in value.items())+'}'
    return json.dumps(value)

class DwindleGeometryTests(unittest.TestCase):
    def test_catalogue_offsets_mirroring_and_unrepresentable_geometry(self):
        layouts=json.loads((ROOT/'dots/quickshell/assets/SnapLayouts.json').read_text())['layouts']
        code='''package.path='./?.lua;'..package.path
local planner=require('config.dwindle_geometry')
local tiled,ops={},{}
hl={dsp={}}
function hl.dsp.focus(args)return args end
function hl.dsp.layout(msg)return msg end
function hl.dispatch(op)ops[#ops+1]=op end
function hl.exec_scheduled_prop_refresh_immediately()end
'''
        for width,height,x,y in [(1920,1048,0,32),(1366,736,1120,1112),(768,1300,-768,24)]:
            for layout in layouts:
                if len(layout['zones'])<2:continue
                items=[dict(address=str(i),x=x+int(z[0]*width),y=y+int(z[1]*height),width=int(z[2]*width),height=int(z[3]*height)) for i,z in enumerate(layout['zones'])]
                code+='\ndo\nlocal items='+lua(items)+'\nlocal area='+lua(dict(x=x,y=y,width=width,height=height))+'''
local plan=planner.plan(items,area);assert(plan,'Snap layout was not representable')
local count={};planner.apply(plan,function(w)count[w.address]=(count[w.address] or 0)+1 end)
for _,w in ipairs(items)do assert(count[w.address]==1,'Each window must enter the native tree once')end
end
'''
        code+='''
local area={x=0,y=0,width=1000,height=800}
assert(not planner.plan({{x=0,y=0,width=800,height=800},{x=400,y=0,width=600,height=800}},area),'Overlaps cannot be tiled exactly')
assert(not planner.plan({{x=20,y=20,width=400,height=700},{x=500,y=20,width=400,height=700}},area),'Free floating margins cannot fill a native tree exactly')
print('PASS: every multi-window Snap layout, monitor sizes/offsets, stable insertion and incompatible free geometry')
'''
        result=subprocess.run(['lua','-'],input=code,cwd=ROOT,text=True,capture_output=True)
        self.assertEqual(result.returncode,0,result.stdout+result.stderr)
