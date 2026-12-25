-- Run from ~/.config/hypr: lua tests/window_close_geometry.lua
package.path='./?.lua;'..package.path
local windows, timers, operations = {}, {}, {}
local monitor={id=1,width=1920,height=1080,scale=1,transform=0,x=0,y=0,reserved={left=0,top=24,right=0,bottom=0}}
hl={plugin={},dsp={window={}}}
function hl.get_config(key) return key=='general:border_size' and 1 or 0 end
function hl.get_window(selector) return windows[selector:gsub('^address:','')] end
function hl.get_windows() local result={};for _,w in pairs(windows) do if w.mapped then result[#result+1]=w end end;return result end
function hl.exec_scheduled_prop_refresh_immediately() end
function hl.timer(callback,options) local t={callback=callback,timeout=options.timeout};timers[#timers+1]=t;return t end
for _,name in ipairs({'fullscreen_state','float','resize','move','set_prop','alter_zorder','tag'}) do hl.dsp.window[name]=function(args) return {name=name,args=args} end end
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
local geometry=dofile('config/window_geometry.lua')
local function reset() windows={};timers={};operations={};geometry=dofile('config/window_geometry.lua') end
local function make(id,workspace,output,class)
 local w={address=tostring(id),pid=id+100,stable_id=id,mapped=true,monitor=output or monitor,workspace={name=workspace or '2'},tags={},class=class or 'test-app',at={x=100,y=150},size={x=700,y=500},fullscreen=0,floating=true}
 -- These fixtures represent windows previously arranged with Snap.
 windows[w.address]=w;geometry.on_placed(w);return w
end
local function flush()
 local batch=timers;timers={}
 for _,timer in ipairs(batch) do if timer.timeout==120 then timer.callback() end end
end
local function close(w) geometry.on_close(w);w.mapped=false end
local function unchanged(w) assert(w.at.x==100 and w.at.y==150 and w.size.x==700 and w.size.y==500) end
local function full(w)
 local area=geometry.area(w.monitor)
 assert(w.at.x==area.x and w.at.y==area.y and w.size.x==area.width and w.size.y==area.height)
 assert(w.fullscreen==0 and w.floating)
 for _,op in ipairs(operations) do assert(op.name~='alter_zorder','Must not raise parent above dialogs') end
end
-- Last normal window fills the exact complete Snap Layout zone; dialogs stay put.
local a,b,dialog=make(1),make(2),make(3,nil,nil,'org.gnome.Loupe')
geometry.remember_existing();close(b);flush();full(a);unchanged(dialog)
-- Closing a dialog alone must not enlarge its parent.
reset();a=make(1);dialog=make(2,nil,nil,'org.gnome.Loupe');geometry.remember_existing();close(dialog);flush();unchanged(a)
-- Closing a portal never expands its host; later normal closes ignore it.
reset();a=make(1);dialog=make(2,nil,nil,'org.freedesktop.impl.portal.desktop.kde');geometry.remember_existing();close(dialog);flush();unchanged(a)
reset();a=make(1);b=make(2);dialog=make(3,nil,nil,'xdg-desktop-portal-gtk');geometry.remember_existing();close(b);flush();full(a);unchanged(dialog)
-- Three to two does nothing; rapid three-to-one coalesces.
reset();a=make(1);b=make(2);local c=make(3);geometry.remember_existing();close(c);flush();unchanged(a);unchanged(b)
close(b);flush();full(a)
reset();a=make(1);b=make(2);c=make(3);geometry.remember_existing();close(c);close(b);flush();full(a)
-- Other workspace/monitor, pinned utilities, and minimized windows do not move.
reset();a=make(1);b=make(2);local other=make(3,'3');local otherMonitor={id=0,width=1366,height=768,scale=1,transform=0,x=1120,y=1080,reserved={left=0,top=24,right=0,bottom=0}}
local remote=make(4,'2',otherMonitor);local minimized=make(5,'special:quickshell-dock');local pinned=make(6);pinned.pinned=true
geometry.remember_existing();close(b);flush();full(a);unchanged(other);unchanged(remote);unchanged(minimized);unchanged(pinned)
-- Fullscreen viewers block automatic placement, and explicitly tiled survivors remain tiled.
reset();a=make(1);b=make(2);local video=make(3,nil,nil,'mpv');video.fullscreen=2;geometry.remember_existing();close(b);flush();unchanged(a)
reset();a=make(1);a.floating=false;b=make(2);geometry.remember_existing();close(b);flush();unchanged(a)
-- Changes during the debounce, reused addresses, and new replacement windows are ignored.
for _,change in ipairs({'position','workspace','identity','replacement'}) do
 reset();a=make(1);b=make(2);geometry.remember_existing();close(b)
 if change=='position' then a.at.x=123
 elseif change=='workspace' then a.workspace.name='4'
 elseif change=='identity' then a.stable_id=999
 else a.mapped=false;a=make(3) end
 flush();assert(a.size.x==700 and a.size.y==500)
end
print('PASS: lone-window complete zone, rapid closes, auxiliary exclusion, monitor/workspace isolation, fullscreen, tiling and stale-identity guards')
local function protect(w)
 local tag
 hl.window_rule=function(spec) if spec.tag then tag=spec.tag end end
 geometry.window_rule({match={class='custom-app'},float=true})
 w.tags={tag..'*'}
end
-- Closing an explicitly placed utility does not resize the ordinary window.
reset();a=make(1);b=make(2);protect(b);geometry.remember_existing();close(b);flush();unchanged(a)
-- An explicitly placed last survivor keeps its configured frame.
reset();a=make(1);b=make(2);protect(a);geometry.remember_existing();close(b);flush();unchanged(a)
-- Matching a dynamic explicit rule during the close debounce also protects it.
reset();a=make(1);b=make(2);geometry.remember_existing();close(b);protect(a);flush();unchanged(a)
print('PASS: explicit-rule close and survivor exclusions, including late dynamic matches')

-- Disconnected clients (real Kitty closes) lose their PID before window.close.
-- The cached address/stable ID remains authoritative; positive conflicts do not.
for _,pid in ipairs({-1,0}) do
 reset();a=make(1);b=make(2,nil,nil,'kitty');geometry.remember_existing()
 local event={};for k,v in pairs(b) do event[k]=v end;event.pid=pid
 geometry.on_close(event);b.mapped=false;flush();full(a)
end
for _,change in ipairs({'stable_id','positive_pid'}) do
 reset();a=make(1);b=make(2,nil,nil,'kitty');geometry.remember_existing()
 local event={};for k,v in pairs(b) do event[k]=v end
 if change=='stable_id' then event.stable_id=999;event.pid=-1 else event.pid=999 end
 geometry.on_close(event);b.mapped=false;flush();unchanged(a)
end
-- A disconnected auxiliary/explicit window still cannot trigger expansion.
for _,kind in ipairs({'auxiliary','explicit'}) do
 reset();a=make(1);b=make(2,nil,nil,kind=='auxiliary' and 'org.gnome.Loupe' or 'kitty')
 if kind=='explicit' then protect(b) end
 geometry.remember_existing();local event={};for k,v in pairs(b) do event[k]=v end;event.pid=-1
 geometry.on_close(event);b.mapped=false;flush();unchanged(a)
end
print('PASS: disconnected Kitty PID, stable identity and positive-PID conflict guards, auxiliary/explicit exclusions')

-- Ordinary cascaded windows keep their frame after another app closes.
-- They must also stay free after the configuration is reloaded at an edge.
for _,reload in ipairs({false,true}) do
 reset();a=make(1);geometry.on_open(a);b=make(2);geometry.on_open(b)
 local area=geometry.area(monitor)
 a.at={x=area.x,y=area.y};local x,y,width,height=a.at.x,a.at.y,a.size.x,a.size.y
 if reload then geometry=dofile('config/window_geometry.lua');geometry.remember_existing() end
 close(b);flush()
 assert(a.at.x==x and a.at.y==y and a.size.x==width and a.size.y==height,'Closing a free window must not expand its neighbour')
end
print('PASS: cascade survivors retain their position and size, including after reload at a monitor corner')
