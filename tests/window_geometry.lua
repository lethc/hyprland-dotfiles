-- Run from ~/.config/hypr: lua tests/window_geometry.lua
package.path = './?.lua;' .. package.path
local windows,operations = {},{}
local monitor={id=1,width=1920,height=1080,scale=1,transform=0,x=0,y=0,reserved={left=0,top=24,right=0,bottom=0}}
hl={plugin={quickshell_snap={}},dsp={window={}}}
function hl.plugin.quickshell_snap.window_role(address,pid,stable)
 local w=windows[address];assert(w.pid==pid and w.stable_id==stable);return w.parent_address,w.modal
end
function hl.get_window(selector) return windows[selector:gsub('^address:','')] end
function hl.get_windows() local result={};for _,w in pairs(windows) do result[#result+1]=w end;return result end
function hl.get_config(key) return key=='general:border_size' and 1 or 0 end
function hl.exec_scheduled_prop_refresh_immediately() end
function hl.timer() return {} end
for _,name in ipairs({'fullscreen_state','float','resize','move','set_prop','alter_zorder','tag'}) do
 hl.dsp.window[name]=function(args) return {name=name,args=args} end
end
function hl.dispatch(op)
 local a=op.args;local w=hl.get_window(a.window);assert(w)
 operations[#operations+1]={kind=op.name,address=w.address}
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
local function make(address,class,pid,width,height)
 local w={address=address,class=class,pid=pid,stable_id=tonumber(address),mapped=true,monitor=monitor,workspace={name='2'},tags={},at={x=100,y=150},size={x=width,y=height},fullscreen=0}
 windows[address]=w;return w
end
local function same(w,rect) assert(w.at.x==rect[1] and w.at.y==rect[2] and w.size.x==rect[3] and w.size.y==rect[4]) end
local function save(w) return {w.at.x,w.at.y,w.size.x,w.size.y} end
local main=make('1','org.kde.dolphin',100,900,700);geometry.on_open(main)
local original=save(main)
local dialog=make('2','org.kde.dolphin',100,540,400);dialog.parent_address='1';dialog.modal=true
geometry.on_open(dialog);same(main,original);assert(dialog.size.x==540 and dialog.size.y==400 and dialog.floating)
assert(dialog.at.x==main.at.x+math.floor((main.size.x-540)/2))
local popup=make('3','browser',200,420,500);popup.parent_address='1'
geometry.on_open(popup);same(main,original);assert(popup.floating)
local viewer=make('4','org.gnome.Loupe',300,900,600);geometry.on_open(viewer);same(main,original);assert(viewer.size.x==900)
local childPos,viewerPos,popupPos=save(dialog),save(viewer),save(popup)
local second=make('5','org.kde.dolphin',100,900,700);assert(not geometry.auxiliary(second));geometry.on_open(second)
same(dialog,childPos);same(viewer,viewerPos);same(popup,popupPos)
same(main,original)
assert(second.size.x==1536 and second.size.y==864)
assert(second.at.x~=main.at.x or second.at.y~=main.at.y,'New apps must expose the previous frame')
assert(second.at.x<main.at.x+main.size.x and main.at.x<second.at.x+second.size.x,'Normal windows should overlap instead of tiling')
-- Fullscreen requests must survive opening, including transient video viewers.
local full=make('7','mpv',500,1920,1080);full.fullscreen=2;full.fullscreen_client=2;full.parent_address='1'
local full_geometry=save(full);local before_ops=#operations
geometry.on_open(full);geometry.place_auxiliary(full,main)
same(full,full_geometry);assert(full.fullscreen==2 and #operations==before_ops)
local client_full=make('8','browser',600,1920,1080);client_full.fullscreen_client=2
before_ops=#operations;geometry.on_open(client_full);assert(#operations==before_ops)
-- Telegram's main window and dialogs must not match the multimedia exception.
local telegram=make('9','org.telegram.desktop',700,700,500);telegram.title='Telegram'
assert(not geometry.is_telegram_media(telegram))
local settings=make('10','org.telegram.desktop',700,460,320);settings.title='Settings';settings.parent_address='9'
assert(not geometry.is_telegram_media(settings));geometry.on_open(settings);assert(settings.fullscreen==0 and settings.size.x==460)
local media=make('11','org.telegram.desktop._account_hash',700,600,400);media.title='Media viewer';media.parent_address='9'
assert(geometry.is_telegram_media(media));geometry.on_open(media);assert(media.fullscreen==2 and media.fullscreen_client==2)
local main_before,full_before,media_before=save(main),save(full),save(media)
local normal=make('12','normal-app',800,700,500);geometry.on_open(normal)
same(full,full_before);assert(full.fullscreen==2);same(media,media_before);assert(media.fullscreen==2)
-- Cross-process portals do not always advertise a parent or modal state.
local stable_parent=save(main)
local current_active=main
hl.get_active_window=function() return current_active end
hl.get_last_window=function() return main end
local portal_positions={}
for i,class in ipairs({'org.freedesktop.impl.portal.desktop.kde','xdg-desktop-portal-gtk','org.freedesktop.impl.portal.desktop.gnome'}) do
 local portal=make(tostring(20+i),class,900+i,640,420);portal.title='Select Project Root'
 assert(geometry.is_portal(portal));geometry.on_open(portal);same(main,stable_parent)
 assert(portal.floating and portal.size.x==640 and portal.size.y==420)
 assert(portal.at.x==main.at.x+math.floor((main.size.x-640)/2))
 portal_positions[#portal_positions+1]={window=portal,frame=save(portal)}
 current_active=portal -- Last window must still resolve across processes.
end
assert(not geometry.is_portal(main))
local newer=make('25','normal-app',1000,700,500);geometry.on_open(newer)
for _,item in ipairs(portal_positions) do same(item.window,item.frame) end
-- Modal fallback also works without the optional native role lookup.
hl.plugin.quickshell_snap=nil
local fallback=make('6','test',400,6000,4000);fallback.tags={'geometry-auxiliary*'}
geometry.on_open(fallback);assert(fallback.floating and fallback.size.x<1920 and fallback.size.y<1080)
assert(fallback.at.x>=0 and fallback.at.y>=24 and fallback.at.x+fallback.size.x<=1920 and fallback.at.y+fallback.size.y<=1080)
print('PASS: fullscreen preservation, Telegram media vs dialogs,  parent/modal dialogs, non-modal browser popup, viewers, same-process main windows, later reflow, bounds and bridge fallback')
-- Explicit placement takes precedence over auxiliary and automatic geometry.
local captured={}
hl.window_rule=function(spec) captured[#captured+1]=spec end
geometry.window_rule({match={class='custom-app'},float=true,size={600,400},tag='user-tag'})
local marker=captured[#captured].tag
local custom=make('30','custom-app',1100,600,400);custom.tags={marker..'*','user-tag'}
local custom_frame=save(custom);before_ops=#operations;geometry.on_open(custom)
assert(#operations==before_ops);same(custom,custom_frame)
custom.modal=true;geometry.on_open(custom);same(custom,custom_frame);assert(#operations==before_ops)
custom.modal=false
local latest=make('31','normal-app',1200,700,500);geometry.on_open(latest);same(custom,custom_frame)
print('PASS: explicit placement survives opening, auxiliary fallback and later normal reflow')
-- Normal openings never resize existing windows, even at three/four and
-- beyond the bottom/right cascade boundary. Cover both screens and rotation.
local outputs={monitor,{id=0,width=1366,height=768,scale=1,transform=0,x=1120,y=1080,reserved={left=0,top=24,right=0,bottom=0}},
 {id=2,width=1920,height=1080,scale=1.5,transform=1,x=-800,y=0,reserved={left=0,top=24,right=0,bottom=0}}}
for _,output in ipairs(outputs) do
 windows={};geometry=dofile('config/window_geometry.lua')
 local area=geometry.area(output)
 local sentinel=make('200','normal-app',3000,400,300);sentinel.workspace={name='8'};local untouched=save(sentinel)
 local list={}
 hl.get_last_window=function() return list[#list] end
 for i=1,9 do
  local saved={};for _,w in ipairs(list) do saved[w.address]=save(w) end
  local w=make(tostring(100+i),'normal-app',2000+i,6000,4000);w.monitor=output
  local before=#operations
  geometry.on_open(w)
  for j=before+1,#operations do assert(operations[j].address==w.address,'Opening may only dispatch to the newcomer') end
  for _,other in ipairs(list) do same(other,saved[other.address]) end
  assert(w.floating and w.size.x==math.min(math.floor(area.monitor_width*.8),area.width)
   and w.size.y==math.min(math.floor(area.monitor_height*.8),area.height))
  assert(w.at.x>=area.x and w.at.y>=area.y and w.at.x+w.size.x<=area.x+area.width and w.at.y+w.size.y<=area.y+area.height)
  if #list>0 then
   local previous=list[#list]
   assert(w.at.x~=previous.at.x or w.at.y~=previous.at.y,'Cascade must not repeat the previous origin at monitor edges')
  else
   assert(w.at.x==area.x+math.floor((area.width-w.size.x)/2) and w.at.y==area.y+math.floor((area.height-w.size.y)/2))
  end
  assert(not geometry.is_arranged(w),'Opening is free floating, not a Snap arrangement')
  list[#list+1]=w
  same(sentinel,untouched)
 end
 -- A manual frame and an existing Snap cell are both left exactly as chosen.
 list[1].size={x=320,y=240};list[1].at={x=area.x+30,y=area.y+50}
 geometry.snap(list[2],output,0,0,.5,1)
 local manual,snapped=save(list[1]),save(list[2])
 local newer=make('150','normal-app',4000,700,500);newer.monitor=output;geometry.on_open(newer)
 same(list[1],manual);same(list[2],snapped)
end
-- Explicit Snap layouts still provide the requested three/four window cells.
local placement=require('config.window_placement')
local area=geometry.area(monitor)
local cells=placement.grid(area,3,12)
assert(cells[1].height==area.height and cells[2].height==cells[3].height)
cells=placement.grid(area,4,12)
for _,cell in ipairs(cells) do assert(math.abs(cell.width*2+12-area.width)<=1 and math.abs(cell.height*2+12-area.height)<=1) end
print('PASS: proportional cascades, 2/3/4/9 openings preserve existing frames, monitor edges/scale/rotation, explicit Snap cells and workspace isolation')

-- Even a small owner in the centre must not disappear behind the newcomer.
windows={};geometry=dofile('config/window_geometry.lua')
local small=make('301','normal-app',5001,300,200);geometry.on_open(small)
small.at={x=800,y=450};small.size={x=300,y=200};local small_before=save(small)
hl.get_last_window=function() return small end
local overlapping=make('302','normal-app',5002,6000,4000);geometry.on_open(overlapping)
same(small,small_before)
assert(not (overlapping.at.x<=small.at.x and overlapping.at.y<=small.at.y
 and overlapping.at.x+overlapping.size.x>=small.at.x+small.size.x
 and overlapping.at.y+overlapping.size.y>=small.at.y+small.size.y),'Small owner must remain accessible')
assert(overlapping.size.x>=420 and overlapping.size.y>=260)
geometry=dofile('config/window_geometry.lua');geometry.remember_existing()
assert(not geometry.is_arranged(overlapping),'Cascades retain their free role after a reload')
print('PASS: small manually resized owners stay accessible; proportional cascade role survives configuration reload')

-- Flush Snap is opt-in and affects only explicit cells, never auxiliary/free windows.
windows={};geometry=dofile('config/window_geometry.lua')
monitor={id=1,width=1366,height=768,scale=1,transform=0,x=1120,y=1080,reserved={left=0,top=24,right=0,bottom=0}}
local a=make('401','normal-app',6001,500,400)
local b=make('402','normal-app',6002,500,400)
local child=make('403','dialog',6003,320,240);child.parent_address=a.address
geometry.on_open(child);local child_before=save(child)
geometry.snap(a,monitor,0,0,.5,1)
geometry.snap(b,monitor,.5,0,.5,1)
geometry.set_snap_flush(true)
same(a,{1120,1104,683,744});same(b,{1803,1104,683,744});same(child,child_before)
local function tagged(w)
 for _,tag in ipairs(w.tags) do if tag=='geometry-snap-flush' then return true end end
 return false
end
assert(tagged(a) and tagged(b) and not tagged(child))
geometry.snap(a,monitor,0,0,1,1);same(a,{1120,1104,1366,744})
geometry.center(a);assert(not tagged(a));local free=save(a)
geometry.set_snap_flush(false);same(a,free);assert(not tagged(b));same(child,child_before)
assert(b.at.x>1803 and b.size.x<683)
print('PASS: flush Snap cells, complete zone, per-window corner tag, free/dialog isolation and reversible preference')

geometry.set_snap_flush(true);geometry.snap(b,monitor,0,0,1,1)
-- A reload finds the cells in place and must not move them, even while the bar reserves nothing.
geometry=dofile('config/window_geometry.lua');do
 local x,y,width,height=b.at.x,b.at.y,b.size.x,b.size.y
 monitor.reserved.top=0;geometry.set_snap_flush(true);monitor.reserved.top=24
 assert(b.at.x==x and b.at.y==y and b.size.x==width and b.size.y==height,'A reload moved a Snap cell')
end
same(b,{1120,1104,1366,744});assert(tagged(b));same(a,free);same(child,child_before)
geometry.set_snap_flush(false);assert(not tagged(b));assert(b.at.x==1129 and b.at.y==1113)
print('PASS: explicit cell tags survive reload and preferences remain reversible')

-- Whole or partial, every edge-to-edge cell has rounded corners unless Settings asks for square ones.
local function has(w,name)
 for _,tag in ipairs(w.tags) do if tag==name then return true end end
 return false
end
windows={};geometry=dofile('config/window_geometry.lua')
local c=make('501','normal-app',7001,500,400)
local d=make('502','normal-app',7002,500,400)
geometry.snap(c,monitor,0,0,.5,1);geometry.snap(d,monitor,.5,0,.5,1)
geometry.set_snap_flush(true)
assert(geometry.snap_corners()=='rounded','Rounded corners are the default')
assert(has(c,'geometry-snap-flush') and not has(c,'geometry-snap-square') and has(d,'geometry-snap-flush') and not has(d,'geometry-snap-square'),'Partial cells are rounded like a whole one')
geometry.snap(c,monitor,0,0,1,1);same(c,{1120,1104,1366,744})
assert(has(c,'geometry-snap-flush') and not has(c,'geometry-snap-square'),'A whole-area cell stays rounded by default')
local before=save(c)
geometry.set_snap_flush(true,'square')
assert(has(c,'geometry-snap-square') and has(d,'geometry-snap-square') and geometry.snap_corners()=='square');same(c,before)
geometry.set_snap_flush(true,'rounded')
assert(not has(c,'geometry-snap-square') and has(c,'geometry-snap-flush'));same(c,before)
assert(not has(d,'geometry-snap-square'),'Half cells follow the same setting')
-- A reload forgets the preference but not the window tags: applying it again fixes them.
geometry=dofile('config/window_geometry.lua');geometry.set_snap_flush(true,'square')
assert(has(c,'geometry-snap-square') and has(c,'geometry-snap-flush'));same(c,before)
geometry.set_snap_flush(true,'rounded');assert(not has(c,'geometry-snap-square'))
geometry.set_snap_flush(false);assert(not has(c,'geometry-snap-flush') and not has(c,'geometry-snap-square'))
geometry.set_snap_flush(false,'square')
assert(not has(c,'geometry-snap-square'),'Square corners only apply to edge-to-edge cells')
assert(not pcall(geometry.set_snap_flush,true,'pointy'))
-- Maximising uses the same whole-area cell.
geometry.set_snap_flush(true,'rounded');geometry.maximize(d)
assert(has(d,'geometry-snap-flush') and not has(d,'geometry-snap-square'))
geometry.set_snap_flush(true,'square');assert(has(d,'geometry-snap-square'))
print('PASS: every edge-to-edge Snap cell is rounded by default, square on request, without moving any window')

-- Hyprland's tag match engine uses an exact tag, not a class/title RE2 pattern.
local registered={}
hl.window_rule=function(spec) registered[spec.name]=spec end
geometry.install_snap_rule()
local flush,square=registered['quickshell-snap-flush'],registered['quickshell-snap-square']
assert(flush.match.tag=='geometry-snap-flush' and square.match.tag=='geometry-snap-square','Tag selectors must not contain regex anchors')
assert(flush.match.float==true and flush.border_size==0 and flush.rounding==nil)
assert(square.match.float==true and square.rounding==0 and square.border_size==nil)
print('PASS: literal Snap tag selectors limit the border and square corners to tagged floating cells')
