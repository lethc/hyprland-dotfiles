local actions=dofile('dots/.scripts/Hyprland/switchActiveWorkspace.lua')
local external={id=1,name='HDMI-A-1'}
local laptop={id=0,name='eDP-1'}
local nextid=0
local function make(name,monitor,count)
 nextid=nextid+1;return {id=nextid,name=name,monitor=monitor,windows=count or 1}
end
local one,two,ten=make('1',external),make('2',external),make('10',external)
local extra,extra1,extra2=make('K:extra',laptop),make('L:extraOne',laptop),make('M:extraTwo',laptop)
local empty=make('5',external,0)
local workspaces={ten,extra2,two,extra1,empty,one,extra,make('special:notes',external),make('special:quickshell-dock',laptop)}
local function choose(current,monitor,direction,expected)
 assert(actions.choose(workspaces,monitor,current,direction)==expected,current.name..' '..direction)
end
choose(one,external,'up',two);choose(two,external,'up',ten);choose(ten,external,'up',one)
choose(one,external,'down',ten);choose(ten,external,'down',two)
choose(extra,laptop,'up',extra1);choose(extra,laptop,'down',extra2)
choose(extra2,laptop,'up',extra);choose(empty,external,'up',ten);choose(empty,external,'down',two)
assert(not actions.choose({extra},laptop,extra,'up'))
assert(not actions.choose({empty},external,empty,'down'))
-- A single display can contain both numeric and named spaces.
local localextra=make('K:extra',external)
assert(actions.choose({one,ten,localextra},external,ten,'up')==localextra)
-- Cursor and focused output deliberately differ. Only the requested output moves.
local dispatched={};local stale=false;local detached=false
hl={
 get_monitor_at_cursor=function() return laptop end,
 get_active_monitor=function() return external end,
 get_active_workspace=function(name) return name==laptop.name and extra or one end,
 get_workspaces=function() return workspaces end,
 get_monitor=function(name) if not detached then return name==laptop.name and laptop or external end end,
 get_workspace=function(selector)
  for _,w in ipairs(workspaces) do if (w.name:match('^%d+$') and w.name or 'name:'..w.name)==selector then
   if stale then return {id=w.id,name=w.name,monitor=external,windows=1} end
   return w
  end end
 end,
 dsp={focus=function(spec) return spec end},
 dispatch=function(spec) dispatched[#dispatched+1]=spec;assert(spec.on_current_monitor==nil) end,
}
actions.switch('up','pointer');assert(dispatched[#dispatched].workspace=='name:L:extraOne')
actions.switch('down','focused');assert(dispatched[#dispatched].workspace=='10')
local count=#dispatched;stale=true;actions.switch('up','pointer');assert(#dispatched==count)
stale=false;detached=true;actions.switch('up','pointer');assert(#dispatched==count)
actions.switch('invalid','pointer');assert(#dispatched==count)
print('PASS: numeric/named order, both directions and wrap, pointer vs focused output, empty/special exclusion, one monitor and stale-output guards')
