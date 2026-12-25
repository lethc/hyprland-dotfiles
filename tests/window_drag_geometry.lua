-- Run from ~/.config/hypr: lua tests/window_drag_geometry.lua
package.path='./?.lua;'..package.path
local windows,timers,operations={},{},{}
local monitor={id=0,width=1366,height=768,scale=1,transform=0,x=1120,y=1080,reserved={left=0,top=24,right=0,bottom=0}}
hl={plugin={},dsp={window={}}}
function hl.get_window(s) return windows[s:gsub('^address:','')] end
function hl.get_windows() local list={};for _,w in pairs(windows) do if w.mapped then list[#list+1]=w end end;return list end
function hl.get_config(k) return k=='general:border_size' and 1 or 0 end
function hl.exec_scheduled_prop_refresh_immediately() end
function hl.timer(f,o) local t={callback=f,options=o,set_enabled=function(self,v) self.enabled=v end};timers[#timers+1]=t;return t end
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
local rebases=0
local bridge={rebase_drag=function(address,pid,id) local w=windows[address];assert(w.pid==pid and w.stable_id==id);rebases=rebases+1 end}
local function snapshot(w,moved,dx) return {address=w.address,pid=w.pid,stable_id=w.stable_id,x=w.at.x+math.min(100,w.size.x/2)+(dx or 0),y=w.at.y+12,moved=moved} end
-- The morph out of a Snap cell runs on 16 ms timers; tests that only care about where it ends run them all.
local function morphing() local list={};for _,t in ipairs(timers) do if t.options.timeout==16 and t.enabled~=false then list[#list+1]=t end end;return list end
local function drain()
 for _=1,200 do
  local list=morphing();if #list==0 then return end
  for _,t in ipairs(list) do t.callback() end
 end
 error('the morph never ended')
end
local function detach(w)
 local first=#operations+1
 g.update_drag(snapshot(w,false),bridge);g.update_drag(snapshot(w,true,30),bridge);drain()
 for i=first,#operations do assert(operations[i].name~='alter_zorder','Automatic reflow must not raise survivors above dialogs') end
end
local function full(w) local a=g.area(w.monitor);assert(w.at.x==a.x and w.at.y==a.y and w.size.x==a.width and w.size.y==a.height) end
local function snap_pair(a,b)
 g.snap(a,monitor,0,0,.5,1);g.snap(b,monitor,.5,0,.5,1)
end
reset();local a,b=make(1),make(2);g.on_open(a);g.on_open(b);snap_pair(a,b)
local initial_a,initial_b=save(a),save(b);local count=#operations
-- Press without motion and a tiny jitter never resize or rearrange anything.
g.update_drag(snapshot(b,false),bridge);g.update_drag(snapshot(b,true,2),bridge);g.update_drag(nil,bridge)
assert(#operations==count);same(a,initial_a);same(b,initial_b)
detach(b);assert(g.is_detached(b));assert(b.size.x==math.floor(monitor.width*.8) and b.size.y==math.floor(monitor.height*.8));full(a);assert(rebases>=1)
-- Opening another app excludes the freely positioned detached window.
local free_b=save(b);local c=make(3);g.on_open(c);same(b,free_b)
g.update_drag(nil,bridge);same(b,free_b)
-- Snap can explicitly rejoin the layout; late drag-end must not overwrite it.
local free_c=save(c)
g.snap(b,monitor,0,0,.5,1);assert(not g.is_detached(b));detach(b);same(c,free_c);g.snap(b,monitor,.5,0,.5,1);local snapped=save(b);g.update_drag(nil,bridge);same(b,snapped)
-- Three -> two uses a new two-cell layout; fourth window on another output stays.
reset();a=make(1);b=make(2);c=make(3);g.on_open(a);g.on_open(b);snap_pair(a,b);g.on_open(c);g.snap(b,monitor,.5,0,.5,.5);g.snap(c,monitor,.5,.5,.5,.5)
local remote=make(4);remote.monitor={id=1,width=1920,height=1080,scale=1,transform=0,x=0,y=0,reserved={left=0,top=24,right=0,bottom=0}}
local remote_before=save(remote);detach(c)
assert(a.at.x+a.size.x<=b.at.x or b.at.x+b.size.x<=a.at.x or a.at.y+a.size.y<=b.at.y or b.at.y+b.size.y<=a.at.y)
local area=g.area(monitor);assert(a.size.y==area.height and b.size.y==area.height);same(remote,remote_before)
-- Moving the restored frame across displays adapts to scale/reserved dimensions.
c.monitor=remote.monitor;c.workspace={name='7'};g.update_drag(snapshot(c,true,60),bridge);drain()
assert(c.size.x==1536 and c.size.y==864)
g.update_drag(nil,bridge);assert(c.at.x>=g.area(c.monitor).x)
-- Protected windows and manual sizes never become automatic drag participants.
for _,kind in ipairs({'dialog','explicit','pinned','fullscreen','tiled','manual','identity'}) do
 reset();a=make(1);b=make(2);g.on_open(a);g.on_open(b);snap_pair(a,b)
 if kind=='dialog' then b.class='org.freedesktop.impl.portal.desktop.kde'
 elseif kind=='explicit' then local tag;hl.window_rule=function(s) if s.tag then tag=s.tag end end;g.window_rule({match={class='test'},float=true});b.tags={tag..'*'}
 elseif kind=='pinned' then b.pinned=true
 elseif kind=='fullscreen' then b.fullscreen=2
 elseif kind=='tiled' then b.floating=false
 elseif kind=='manual' then b.size.x=b.size.x+40 end
 local before_a,before_b=save(a),save(b)
 if kind=='identity' then local s=snapshot(b,true);s.pid=999;g.update_drag(s,bridge) else detach(b) end
 g.update_drag(nil,bridge);same(a,before_a);same(b,before_b)
end
-- Reload detection seeds only layout-aligned cells and starts a single watcher.
reset();a=make(1);b=make(2);g.on_open(a);g.on_open(b);snap_pair(a,b);g=dofile('config/window_geometry.lua');g.remember_existing();g.remember_existing();local repeats=0
for _,t in ipairs(timers) do if t.options.type=='repeat' then repeats=repeats+1 end end;assert(repeats==1);detach(b);full(a)
print('PASS: drag threshold, 80% restoration, 2->1/3->2 reflow, detached/free state, Snap precedence, monitor changes, protected/manual/stale windows and reload lifecycle')

-- Moving a free cascaded app never changes its size or its neighbour's frame.
reset();a=make(1);b=make(2);g.on_open(a);g.on_open(b)
local before_a,before_b=save(a),save(b);local count=#operations
detach(b);g.update_drag(nil,bridge)
same(a,before_a);same(b,before_b);assert(#operations==count and not g.is_detached(b))
print('PASS: dragging free cascaded windows does not invoke Snap restoration or neighbour reflow')


-- Real 0.57 Lua windows use hex strings; C++ drag_state publishes integers.
for _,flush in ipairs({false,true}) do
 reset();a=make(10);b=make(11)
 a.stable_id='1800000a';b.stable_id='1800000b'
 g.set_snap_flush(flush);g.on_open(a);g.on_open(b);snap_pair(a,b)
 -- Test the cold reload path before Quickshell reapplies the style preference.
 g=dofile('config/window_geometry.lua');g.remember_existing()
 assert(g.is_arranged(a) and g.is_arranged(b),'Flush cells must seed at their real edges')
 local calls=0
 local native={rebase_drag=function(address,pid,id)
  assert(address==b.address and pid==b.pid and id==b.stable_id);calls=calls+1
 end}
 local press=snapshot(b,false);press.stable_id=tonumber(b.stable_id,16)
 local motion=snapshot(b,true,30);motion.stable_id=press.stable_id
 g.update_drag(press,native);g.update_drag(motion,native);drain()
 assert(calls>=1 and g.is_detached(b))
 assert(b.size.x==math.floor(monitor.width*.8) and b.size.y==math.floor(monitor.height*.8))
 for _,tag in ipairs(b.tags) do
  assert(tag~='geometry-snap-flush' and tag:sub(1,19)~='geometry-snap-cell-','Detached windows recover normal corners')
 end
 g.update_drag(nil,native)
end
-- Reused/malformed identities cannot move a window even when ID types differ.
for _,id in ipairs({tonumber('1800000b',16)+1,'not-hex'}) do
 reset();b=make(11);b.stable_id='1800000b';g.snap(b,monitor,0,0,1,1)
 local before=save(b);local count=#operations
 local s=snapshot(b,false);s.stable_id=id;g.update_drag(s,bridge)
 s=snapshot(b,true,30);s.stable_id=id;g.update_drag(s,bridge);drain();g.update_drag(nil,bridge)
 same(b,before);assert(#operations==count)
end
print('PASS: 0.57 mixed hex/integer drag identities, flush reload seeding, corner restoration and stale-ID rejection')


-- Leaving the full Snap cell morphs the frame instead of jumping, keeping the pointer at the same spot in it.
local function pointer_state(w,x,y,moved) return {address=w.address,pid=w.pid,stable_id=w.stable_id,x=x,y=y,moved=moved} end
reset();b=make(2);g.on_open(b);g.snap(b,monitor,0,0,1,1)
local cell=save(b);local area=g.area(monitor)
local px,py=cell[1]+math.floor(cell[3]*.25),cell[2]+10
local pointer
local live_bridge={rebase_drag=function() end,drag_state=function() return pointer end}
pointer=pointer_state(b,px,py,false);g.update_drag(pointer,live_bridge)
pointer=pointer_state(b,px+30,py,true);g.update_drag(pointer,live_bridge)
assert(g.is_detached(b) and #morphing()==1,'the detach starts one morph timer, not a jump')
same(b,cell)
local widths,heights={},{}
for step=1,g.restore_steps do
 local t=morphing()[1];if not t then break end
 t.callback()
 widths[#widths+1]=b.size.x;heights[#heights+1]=b.size.y
 -- The pointer stays inside the frame at the same fraction it was grabbed at.
 assert(pointer.x>=b.at.x and pointer.x<=b.at.x+b.size.x and pointer.y>=b.at.y and pointer.y<=b.at.y+b.size.y)
end
assert(#morphing()==0,'the last tick lands and stops the timer')
for i=2,#widths do assert(widths[i]<=widths[i-1] and heights[i]<=heights[i-1],'shrinks monotonically') end
assert(widths[1]<cell[3] and widths[1]>math.floor(monitor.width*.8),'the first frame is part way, not the end')
assert(b.size.x==math.floor(monitor.width*.8) and b.size.y==math.floor(monitor.height*.8))
g.update_drag(nil,live_bridge);assert(g.is_detached(b))
print('PASS: leaving a Snap cell morphs to the free size and ends on it')

-- Releasing the button mid-morph lands on the final frame, never a half-way one.
reset();b=make(2);g.on_open(b);g.snap(b,monitor,0,0,1,1)
pointer=pointer_state(b,px,py,false);g.update_drag(pointer,live_bridge)
pointer=pointer_state(b,px+30,py,true);g.update_drag(pointer,live_bridge)
morphing()[1].callback();morphing()[1].callback()
assert(b.size.x>math.floor(monitor.width*.8))
g.update_drag(nil,live_bridge)
assert(#morphing()==0 and b.size.x==math.floor(monitor.width*.8) and b.size.y==math.floor(monitor.height*.8))
print('PASS: a release mid-morph lands on the final free frame')

-- Dropping on a Snap zone mid-morph stops it: the zone places the window, the morph never overwrites it.
reset();b=make(2);g.on_open(b);g.snap(b,monitor,0,0,1,1)
pointer=pointer_state(b,px,py,false);g.update_drag(pointer,live_bridge)
pointer=pointer_state(b,px+30,py,true);g.update_drag(pointer,live_bridge)
morphing()[1].callback()
g.snap(b,monitor,.5,0,.5,1);local zone=save(b)
assert(#morphing()==0);g.update_drag(nil,live_bridge);same(b,zone)
print('PASS: snapping mid-morph cancels it')

-- Without animation (restore_steps = 0) the restore is immediate, as before.
reset();b=make(2);g.on_open(b);g.restore_steps=0;g.snap(b,monitor,0,0,1,1)
pointer=pointer_state(b,px,py,false);g.update_drag(pointer,live_bridge)
pointer=pointer_state(b,px+30,py,true);g.update_drag(pointer,live_bridge)
assert(#morphing()==0 and b.size.x==math.floor(monitor.width*.8))
print('PASS: restore_steps = 0 restores at once')
