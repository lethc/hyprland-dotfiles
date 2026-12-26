-- Workspace-native layouts must supersede floating placement, but not dialogs.
package.path='./?.lua;'..package.path
local windows,ops,timers={}, {}, {}
local m={id=1,name='HDMI-A-1',width=1920,height=1080,scale=1,transform=0,x=0,y=0,reserved={left=0,top=24,right=0,bottom=0}}
local ws={id=5,name='5',monitor=m,tiled_layout='dwindle'}
hl={plugin={},dsp={window={}}}
function hl.get_window(s)return windows[s:gsub('^address:','')]end
function hl.get_windows()local list={};for _,w in pairs(windows)do if w.mapped then list[#list+1]=w end end;return list end
function hl.get_config(k)return k=='general:border_size' and 1 or 0 end
function hl.timer(f,o)timers[#timers+1]={f=f,o=o};return {} end
function hl.exec_scheduled_prop_refresh_immediately()end
for _,name in ipairs({'fullscreen_state','float','resize','move','set_prop','alter_zorder','tag'})do hl.dsp.window[name]=function(a)return {name=name,args=a}end end
function hl.dispatch(op)
 if op.event then return end;ops[#ops+1]=op;local a=op.args;local w=hl.get_window(a.window);assert(w)
 if op.name=='float'then w.floating=a.action=='enable';if w.floating then w.hidden=false;w.accepts_input=true end
 elseif op.name=='resize'then w.size={x=a.x,y=a.y}
 elseif op.name=='move'then w.at={x=a.x,y=a.y}
 elseif op.name=='fullscreen_state'then w.fullscreen=a.internal;w.fullscreen_client=a.client
 elseif op.name=='tag' then
  local tag=a.tag:sub(2);local tags={}
  for _,existing in ipairs(w.tags) do if existing~=tag then tags[#tags+1]=existing end end
  if a.tag:sub(1,1)=='+' then tags[#tags+1]=tag end
  w.tags=tags
 end
end
function hl.dsp.event(data)return {event=data}end
function hl.workspace_rule(spec)
 ws.tiled_layout=spec.layout
 return {set_enabled=function(self,enabled)if enabled then ws.tiled_layout=spec.layout end end}
end
local g=require('config.window_geometry');local actions=require('config.window_actions')
local function make(id,class,space)
 local w={address=tostring(id),pid=100+id,stable_id=id,mapped=true,monitor=m,workspace=space or ws,class=class or 'normal',tags={},at={x=100,y=150},size={x=700,y=500},floating=true,fullscreen=0}
 windows[w.address]=w;return w
end
local a=make(1);g.on_open(a);local b=make(2);g.on_open(b)
local portal=make(3,'org.freedesktop.impl.portal.desktop.kde')
local remote=make(4,'normal',{name='6',id=6,monitor=m});local pinned=make(5);pinned.pinned=true
local explicit=make(6);local marker
hl.window_rule=function(s)if s.tag then marker=s.tag end end
g.window_rule({match={class='custom'},size={700,500}});explicit.tags={marker..'*'}
for _,mode in ipairs({'dwindle','scrolling','master','monocle'})do
 actions.set_layout(ws,mode);assert(ws.tiled_layout==mode and g.uses_native_layout(ws))
 assert(not a.floating and not b.floating and portal.floating and explicit.floating and pinned.floating and remote.floating)
 local c=make(10);g.on_open(c);assert(not c.floating,'New normal windows must remain native tiled');c.mapped=false
 local before=#ops
 for _,timer in ipairs(timers)do if timer.o.type=='oneshot' and timer.o.timeout==180 then timer.f()end end
 assert(#ops==before,'Late floating settle must not override native layout')
end
a.hidden=true;b.hidden=true;a.accepts_input=false;b.accepts_input=false -- Monocle hides inactive tiled targets.
a.at={x=10,y=40};a.size={x=800,y=600};b.at={x=810,y=40};b.size={x=1100,y=600}
actions.set_layout(ws,'auto');assert(a.floating and b.floating and not g.uses_native_layout(ws));assert(portal.size.x==700 and explicit.size.x==700)
assert(a.at.x==10 and a.at.y==40 and a.size.x==800 and a.size.y==600,'Native geometry must survive release to floating')
assert(b.at.x==810 and b.size.x==1100,'Release must not cascade or reuse old floating geometry')
-- Native allocations include title bars, while floating client sizes do not.
actions.set_layout(ws,'dwindle')
a.at={x=10,y=40};a.size={x=800,y=600}
local original_bar=g.hyprbar_height
g.hyprbar_height=function()return 32 end
actions.set_layout(ws,'auto')
assert(a.at.x==10 and a.at.y==72 and a.size.x==800 and a.size.y==568,'Reappearing title bars must stay inside the original outer frame')
assert(not g.is_arranged(a),'Released windows must be freely movable, not an old Snap cell')
g.hyprbar_height=original_bar
local c=make(11);g.on_open(c);assert(c.floating)
assert(not g.uses_native_layout(remote.workspace))
assert(not pcall(actions.set_layout,ws,'nonexistent'))
print('PASS: native layouts, future windows, queued-settle suppression, automatic restore, protected windows and workspace isolation')
