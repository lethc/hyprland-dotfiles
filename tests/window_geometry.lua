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
for _,name in ipairs({'fullscreen_state','float','resize','move','set_prop','alter_zorder'}) do
 hl.dsp.window[name]=function(args) return {name=name,args=args} end
end
function hl.dispatch(op)
 local a=op.args;local w=hl.get_window(a.window);assert(w)
 operations[#operations+1]={kind=op.name,address=w.address}
 if op.name=='resize' then w.size={x=a.x,y=a.y}
 elseif op.name=='move' then w.at={x=a.x,y=a.y}
 elseif op.name=='float' then w.floating=a.action=='enable'
 elseif op.name=='fullscreen_state' then w.fullscreen=a.internal;w.fullscreen_client=a.client end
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
assert(main.at.x+main.size.x<=second.at.x or second.at.x+second.size.x<=main.at.x or main.at.y+main.size.y<=second.at.y or second.at.y+second.size.y<=main.at.y)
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
-- Opening 3/4 normal windows must fill the monitor with the requested layout,
-- including when free space could accommodate a small new window. Exercise
-- both displays, scale/rotation and isolation from unrelated workspaces.
local outputs={monitor,{id=0,width=1366,height=768,scale=1,transform=0,x=1920,y=515,reserved={left=0,top=24,right=0,bottom=0}},
 {id=2,width=1920,height=1080,scale=1.5,transform=1,x=-800,y=0,reserved={left=0,top=24,right=0,bottom=0}}}
for _,output in ipairs(outputs) do
 windows={}
 geometry=dofile('config/window_geometry.lua')
 local function open(id)
  local w=make(tostring(100+id),'normal-app',2000+id,300,200);w.monitor=output
  geometry.on_open(w);return w
 end
 local a=open(1);local b=open(2)
 local sentinel=make('200','normal-app',3000,400,300);sentinel.workspace={name='8'};local untouched=save(sentinel)
 -- Small preexisting frames deliberately leave enough room for placement.find.
 a.size={x=150,y=120};b.size={x=150,y=120}
 local c=open(3);local area=geometry.area(output);local list={a,b,c};local big,small=0,0
 for _,w in ipairs(list) do
  if w.size.y==area.height then big=big+1;assert(w.at.x==area.x)
  else small=small+1;assert(w.at.x>area.x and math.abs(w.size.y*2+12-area.height)<=1) end
 end
 assert(big==1 and small==2,'Three must use a main half plus two stacked quarters')
 local d=open(4);list={a,b,c,d}
 for _,w in ipairs(list) do
  assert(math.abs(w.size.x*2+12-area.width)<=1 and math.abs(w.size.y*2+12-area.height)<=1,'Four must use symmetric quarters')
  assert(w.at.x>=area.x and w.at.y>=area.y and w.at.x+w.size.x<=area.x+area.width and w.at.y+w.size.y<=area.y+area.height)
  for _,other in ipairs(list) do if w~=other then
   assert(w.at.x+w.size.x<=other.at.x or other.at.x+other.size.x<=w.at.x or w.at.y+w.size.y<=other.at.y or other.at.y+other.size.y<=w.at.y,'No overlap')
  end end
 end
 same(sentinel,untouched)
end
print('PASS: third-window main/stack layout, fourth-window symmetric quarters, no free-space bypass; external/laptop/scaled portrait and workspace isolation')
