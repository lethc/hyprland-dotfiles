-- Run from ~/.config/hypr: lua tests/notes_pair.lua
package.path='./?.lua;'..package.path
package.loaded['config.variable']={special_notes_pair='notes-pair'}
package.loaded['config.window_geometry']={cancel_pending=function() end,can_manage=function() return true end,auxiliary=function() return false end}

local pair,parked='special:notes-pair','special:notes-pair-inactive'
local windows,launched,visible,onOpen,nextId={},{},false,nil,0
-- Fake /proc: pid -> {name=, children={...}}
local processes={}
local realOpen=io.open
io.open=function(path,mode)
    local pid,rest=path:match('^/proc/(%d+)/(.*)$')
    if not pid then return realOpen(path,mode) end
    local process=processes[tonumber(pid)]
    if not process then return nil end
    local text=rest=='comm' and process.name..'\n' or table.concat(process.children,' ')
    return {read=function() return text end,close=function() end}
end

hl={dsp={window={},workspace={}}}
for _,name in ipairs({'close','move','float','fullscreen_state'}) do hl.dsp.window[name]=function(a) return {name=name,args=a} end end
function hl.dsp.workspace.toggle_special() return {name='toggle'} end
function hl.dsp.focus() return {name='focus'} end
function hl.dsp.layout() return {name='layout'} end
function hl.dispatch(op)
    if op.name=='toggle' then visible=not visible
    elseif op.name=='close' then windows[op.args.window:gsub('^address:','')]=nil
    elseif op.name=='move' then windows[op.args.window:gsub('^address:','')].workspace={name=op.args.workspace}
    end
end
function hl.get_windows() local list={} for _,w in pairs(windows) do list[#list+1]=w end return list end
function hl.get_active_special_workspace() return visible and {name=pair} or nil end
function hl.get_active_window() return nil end
function hl.on(_,callback) onOpen=callback end
function hl.timer() return {set_enabled=function() end} end
function hl.exec_cmd(command) launched[#launched+1]=command:match('notes%-pair%-(%a+)') or 'obsidian' end

local classes={tv='notes-pair-tv',search='notes-pair-search',obsidian='obsidian'}
-- The window of a launched command appears; a terminal starts in its picker.
local function appear(kind)
    nextId=nextId+1
    local pid=100*nextId
    processes[pid]={name='foot',children={pid+1}}
    processes[pid+1]={name='tv',children={}}
    local window={address=tostring(nextId),class=classes[kind],pid=pid,fullscreen=0,floating=false,workspace={name=pair}}
    windows[window.address]=window
    onOpen(window)
    return window
end
local function appearAll() local pending=launched;launched={};local list={} for _,kind in ipairs(pending) do list[kind]=appear(kind) end return list end
local function alive(window) return windows[window.address]~=nil end
local function check(label,ok) if not ok then error('FAIL: '..label,2) end end

local notes=dofile('config/notes_pair.lua')
local function notesKey() notes.open('television') end
local function searchKey() notes.open('search') end

-- SUPER + C on an empty pair.
notesKey()
check('shows the pair',visible)
check('launches the file picker and Obsidian',table.concat(launched,',')=='tv,obsidian')
local first=appearAll()
notesKey() check('SUPER + C hides it again',not visible)
notesKey() check('and shows it',visible and alive(first.tv) and #launched==0)

-- SUPER + SHIFT + C replaces the picker in the same place.
searchKey()
check('the other picker is closed',not alive(first.tv))
check('only the search launches',table.concat(launched,',')=='search' and visible)
local second=appearAll()
searchKey() check('SUPER + SHIFT + C hides its search',not visible)
searchKey() check('and shows it',visible and alive(second.search))

-- SUPER + C only hides and shows what SUPER + SHIFT + C opened.
notesKey()
check('SUPER + C hides the search',not visible)
notesKey()
check('and shows that same search',visible and alive(second.search) and #launched==0)
notesKey() notesKey()
check('as often as wanted',visible and alive(second.search) and #launched==0)

-- Once the search has been quit, SUPER + C starts the file picker.
windows[second.search.address]=nil
notesKey() check('hides what is left',not visible and #launched==0)
notesKey()
check('then starts the file picker',visible and table.concat(launched,',')=='tv')
local third=appearAll()

-- A terminal editing a note is put aside, never closed, and comes back.
processes[third.tv.pid].children={third.tv.pid+1}
processes[third.tv.pid+1]={name='nvim',children={}}
searchKey()
check('the editor survives',alive(third.tv) and third.tv.workspace.name==parked)
local fourth=appearAll()
notesKey() notesKey()
check('SUPER + C keeps the search meanwhile',alive(fourth.search) and third.tv.workspace.name==parked)
windows[fourth.search.address]=nil
notesKey() notesKey()
check('the editor returns once the search is gone',third.tv.workspace.name==pair and #launched==0)

-- Hidden again while the search is still starting.
windows={};visible=false;launched={}
notes=dofile('config/notes_pair.lua')
searchKey() notesKey() notesKey()
check('the starting search is kept',table.concat(launched,',')=='search,obsidian')

-- The other shortcut pressed before the first terminal appeared.
windows={};visible=false;launched={}
notes=dofile('config/notes_pair.lua')
notesKey() searchKey()
local late=appearAll()
check('the unwanted picker closes on arrival',not alive(late.tv) and alive(late.search))

-- Without process information a terminal is kept.
windows={};visible=false;launched={}
notes=dofile('config/notes_pair.lua')
notesKey()
local unknown=appearAll()
processes[unknown.tv.pid]=nil
searchKey()
check('unknown state is never closed',alive(unknown.tv) and unknown.tv.workspace.name==parked)
print('PASS: notes pair shortcuts, replacement, editor safety and late windows')
