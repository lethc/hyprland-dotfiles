-- Run from ~/.config/hypr: lua tests/window_drag_geometry.lua
package.path='./?.lua;'..package.path
local windows,timers,operations={},{},{}
local monitor={id=0,width=1366,height=768,scale=1,transform=0,x=1120,y=1080,reserved={left=0,top=24,right=0,bottom=0}}
hl={plugin={},dsp={window={}}}
function hl.get_window(s) return windows[s:gsub('^address:','')] end
function hl.get_windows() local list={};for _,w in pairs(windows) do if w.mapped then list[#list+1]=w end end;return list end
function hl.get_config(k) return k=='general:border_size' and 1 or 0 end
function hl.exec_scheduled_prop_refresh_immediately() end
function hl.timer(f,o) timers[#timers+1]={callback=f,options=o};return timers[#timers] end
for _,name in ipairs({'fullscreen_state','float','resize','move','set_prop','alter_zorder','tag'}) do hl.dsp.window[name]=function(a) return {name=name,args=a} end end
function hl.dispatch(op)
 operations[#operations+1]=op;local a=op.args;local w=hl.get_window(a.window);assert(w)
 if op.name=='resize' then w.size={x=a.x,y=a.y}
 elseif op.name=='move' then w.at={x=a.x,y=a.y}
 elseif op.name=='float' then w.floating=a.action=='enable'
 elseif op.name=='fullscreen_state' then w.fullscreen=a.internal;w.fullscreen_client=a.client
 elseif op.name=='tag' then
  local tag=a.tag:sub(2);local tags={}
  for _,existing in ipairs(w.tags) do if existing~=tag then tags[#tags+1]=existing end end
  if a.tag:sub(1,1)=='+' then tags[#tags+1]=tag end
  w.tags=tags
 end
end
local g
local function reset() windows={};timers={};operations={};g=dofile('config/window_geometry.lua') end
local function make(id,class)
 local w={address=tostring(id),pid=100+id,stable_id=id,class=class or 'normal-app',mapped=true,monitor=monitor,workspace={name='2'},tags={},at={x=1400,y=1215},size={x=700,y=500},fullscreen=0,floating=true}
 windows[w.address]=w;return w
end
local function save(w) return {w.at.x,w.at.y,w.size.x,w.size.y} end
local function same(w,r) assert(w.at.x==r[1] and w.at.y==r[2] and w.size.x==r[3] and w.size.y==r[4]) end

local function full(w)
 local area=g.area(w.monitor)
 assert(w.floating and w.fullscreen==0 and w.fullscreen_client==1)
 assert(w.at.x==area.x and w.at.y==area.y and w.size.x==area.width and w.size.y==area.height)
end
reset();g.on_close(nil);local a,b=make(1),make(2);local original,neighbour=save(a),save(b)
g.maximize(a,true);full(a);same(b,neighbour)
-- Duplicate maximise is idempotent and does not overwrite the restore frame.
g.maximize(a,true);full(a);g.maximize(a,false);same(a,original);same(b,neighbour)
assert(a.floating and a.fullscreen==0 and a.fullscreen_client==0)
-- Hyprbar toggles, and an already complete top-drop can be restored.
g.maximize(a);full(a);g.maximize(a);same(a,original)
g.snap(a,monitor,0,0,1,1);g.maximize(a,true);assert(a.size.x==math.floor(monitor.width*.8))
-- A manual move/resize makes old restore geometry obsolete.
g.maximize(a,true);a.at.x=a.at.x+80;local moved=save(a);g.maximize(a,false);same(a,moved)
-- Genuine fullscreen, minimized and closed windows are left alone.
a.fullscreen=2;local before=save(a);g.maximize(a,true);same(a,before);assert(a.fullscreen==2)
a.fullscreen=0;a.workspace.name='special:quickshell-dock';g.maximize(a,true);same(a,before)
a.workspace.name='2';a.mapped=false;g.maximize(a,true);same(a,before)
-- A replacement identity never inherits the original restore frame.
reset();a=make(1);g.maximize(a,true);g.on_close(a);a.mapped=false;a=make(2);g.snap(a,monitor,0,0,1,1);g.maximize(a,false)
assert(a.size.x==math.floor(monitor.width*.8))
-- Tiled windows become floating on explicit maximise; a remote window stays put.
reset();a=make(1);a.floating=false;b=make(2);local remote=save(b);g.maximize(a,true);full(a);same(b,remote)
print('PASS: complete floating zone, CSD state, restore/toggle, duplicate requests, top-drop restore, manual geometry, fullscreen/minimized/closed exclusion and tiled conversion')
