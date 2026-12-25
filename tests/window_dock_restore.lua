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

reset();local a,b=make(1),make(2);local neighbour=save(b)
g.restore_dock(a,1310,1215,820,510,1120,1080,true,true)
assert(a.at.x==1310 and a.at.y==1215 and a.size.x==820 and a.size.y==510 and a.floating)
same(b,neighbour);assert(not g.is_arranged(a))
-- A moved monitor preserves relative coordinates, and unplugged output geometry fits.
a.monitor={id=1,width=1920,height=1080,scale=1,transform=0,x=0,y=0,reserved={left=0,top=24,right=0,bottom=0}}
g.restore_dock(a,1310,1215,820,510,1120,1080,true,true)
assert(a.at.x==190 and a.at.y==135 and a.size.x==820)
g.restore_dock(a,5000,-100,4000,3000,1120,1080,true,true)
local area=g.area(a.monitor);assert(a.at.x>=area.x and a.at.y>=area.y and a.at.x+a.size.x<=area.x+area.width and a.at.y+a.size.y<=area.y+area.height)
-- Title-bar height is included in bounds but saved client coordinates stay exact.
hl.plugin.hyprbars={};hl.get_config=function(k) if k=='plugin:hyprbars:enabled' then return true elseif k=='plugin:hyprbars:bar_height' then return 40 elseif k=='general:border_size' then return 1 end return 0 end
g.restore_dock(a,150,180,800,500,0,0,true,true)
assert(a.at.x==150 and a.at.y==180 and a.size.x==800 and a.size.y==500)
-- Native tiling stays tiled; parked and closed windows cannot be moved by stale restores.
g.restore_dock(a,150,180,800,500,0,0,false,false);assert(not a.floating)
local old=save(a);a.workspace.name='special:quickshell-dock';g.restore_dock(a,0,0,10,10,0,0,true,true);same(a,old)
a.workspace.name='2';a.mapped=false;g.restore_dock(a,0,0,10,10,0,0,true,true);same(a,old)
print('PASS: dock client geometry, monitor-relative restore/clamp, Hyprbar bounds, free/tiled state and stale-window exclusion')
