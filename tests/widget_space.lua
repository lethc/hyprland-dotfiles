-- The "beside" layout opens, snaps, completes and drops windows without covering the desktop widget.
package.path = './?.lua;' .. package.path
local windows, timers, handlers, events = {}, {}, {}, {}
local function monitor(id, name, x, width, height)
    return { id = id, name = name, width = width, height = height, scale = 1, transform = 0, x = x, y = 0,
        reserved = { left = 0, top = 24, right = 0, bottom = 0 } }
end
local A, B = monitor(1, 'A', 0, 1920, 1080), monitor(0, 'B', 1920, 1366, 768)
hl = { plugin = {}, dsp = { window = {}, event = function(data) return { event = data } end }, window_rule = function() end,
    get_window = function(s) return windows[s:gsub('^address:', '')] end,
    get_windows = function(filter) local list = {}
        for _, w in pairs(windows) do if not (filter and filter.workspace) or w.workspace.name == filter.workspace then list[#list + 1] = w end end
        return list end,
    get_config = function(k) return k == 'general:border_size' and 1 or 0 end, config = function() end,
    timer = function(run) timers[#timers + 1] = run; return { set_enabled = function() end } end,
    on = function(name, run) handlers[name] = run end,
    exec_scheduled_prop_refresh_immediately = function() end,
    workspace_rule = function() return { set_enabled = function() end } end }
for _, name in ipairs({ 'fullscreen_state', 'float', 'resize', 'move', 'set_prop', 'alter_zorder', 'tag', 'fullscreen' }) do
    hl.dsp.window[name] = function(a) return { name = name, args = a } end
end
local native = 0
function hl.dispatch(op)
    if op.event then events[#events + 1] = op.event; return end
    if op.name == 'fullscreen' then native = native + 1; return end
    local a, w = op.args, hl.get_window(op.args.window)
    if op.name == 'resize' then w.size = { x = a.x, y = a.y }
    elseif op.name == 'move' then w.at = { x = a.x, y = a.y }
    elseif op.name == 'float' then w.floating = a.action == 'enable'
    elseif op.name == 'fullscreen_state' then w.fullscreen, w.fullscreen_client = a.internal, a.client
    elseif op.name == 'tag' then
        local tags = {}
        for _, tag in ipairs(w.tags) do if tag ~= a.tag:sub(2) then tags[#tags + 1] = tag end end
        if a.tag:sub(1, 1) == '+' then tags[#tags + 1] = a.tag:sub(2) end
        w.tags = tags
    end
end
local g, actions, space = require('config.window_geometry'), require('config.window_actions'), require('config.widget_space')
actions.set_default_layout('auto')
space.setup()
local one, two, other = { name = '1', monitor = A }, { name = '2', monitor = A }, { name = '3', monitor = B }
local function make(id, workspace, x, y, width, height)
    local w = { address = tostring(id), pid = 100 + id, stable_id = id, class = 'app', mapped = true, monitor = workspace.monitor,
        workspace = workspace, tags = {}, at = { x = x or 100, y = y or 100 }, size = { x = width or 700, y = height or 500 },
        floating = true, fullscreen = 0, fullscreen_client = 0 }
    windows[w.address] = w
    return w
end
local function is(w, x, y, width, height)
    local got = ('%d %d %d %d'):format(w.at.x, w.at.y, w.size.x, w.size.y)
    assert(got == ('%d %d %d %d'):format(x, y, width, height), got .. debug.traceback())
end
local function wait() local list = timers; timers = {}; for _, run in ipairs(list) do run() end end

-- The widget takes 300 px at the right of A; B has none.
assert(space.update({ A = { 0, 300 } }) == '')
local full, half, free, away = make(1, one), make(2, one), make(3, one, 1000, 200, 800, 500), make(4, other)
local clear = make(5, one, 50, 100, 600, 500)
g.snap(full, A, 0, 0, 1, 1); g.snap(half, A, .5, 0, .5, 1); g.snap(away, B, 0, 0, 1, 1)
is(full, 9, 33, 1902, 1038)
full.fullscreen_client = 1 -- its title bar offers to restore it
-- Choosing it moves only what covers the widget; the cells take their share of the new room.
actions.set_layout(one, 'beside')
assert(events[1] == 'workspace-layout,beside 1' and actions.chosen() == 'beside 1' and not g.uses_native_layout(one))
is(full, 9, 33, 1602, 1038); is(half, 816, 33, 795, 1038); is(free, 811, 200, 800, 500); is(clear, 50, 100, 600, 500)
is(away, 1929, 33, 1348, 726); assert(full.fullscreen_client == 1)
-- New windows, the centred size, the whole area and dialogs stay beside it.
local new = make(6, one); g.on_open(new)
assert(new.at.x >= 9 and new.at.x + new.size.x <= 1611 and new.size.x == 1296, new.size.x)
g.center(new); is(new, 162, 120, 1296, 864)
g.toggle_maximized(new); is(new, 9, 33, 1602, 1038); assert(native == 0)
g.toggle_maximized(new); is(new, 162, 120, 1296, 864)
g.toggle_maximized(away); assert(native == 1)
-- Edge to edge cells keep a margin next to the widget only.
g.set_snap_flush(true); is(full, 0, 24, 1611, 1056); g.set_snap_flush(false); is(full, 9, 33, 1602, 1038)
-- The widget moves to the left, to the middle and back.
space.update({ A = { 400, 0 } }); is(full, 409, 33, 1502, 1038); assert(clear.at.x == 409)
assert(space.on('A') and not space.on('B'))
space.update({ A = { 0, 0 } }); assert(space.on('A')); is(full, 9, 33, 1902, 1038)
space.update({}); assert(not space.on('A')); is(full, 9, 33, 1902, 1038)
assert(space.update({ A = { 0, 300 } }) == 'beside 1'); is(full, 9, 33, 1602, 1038)
-- A window dropped over the widget goes back beside it; one of another layout stays.
local bridge = { rebase_drag = function() end }
local function drop(w, x)
    local function state() return { address = w.address, pid = w.pid, stable_id = w.stable_id, x = w.at.x + 5, y = w.at.y + 5, moved = true } end
    g.update_drag(state(), bridge); w.at.x = x; g.update_drag(state(), bridge); g.update_drag(nil, bridge)
end
drop(clear, 1300); is(clear, 1011, 100, 600, 500)
drop(clear, 700); is(clear, 700, 100, 600, 500)
local loose = make(7, two, 100, 100, 600, 500); drop(loose, 1300); is(loose, 1300, 100, 600, 500)
-- Sent to the workspace that has room for the widget, and out of it.
loose.workspace = one; handlers['window.move_to_workspace'](loose); wait(); is(loose, 1011, 100, 600, 500)
full.workspace = two; handlers['window.move_to_workspace'](full); wait(); is(full, 9, 33, 1902, 1038)
full.workspace = one; handlers['window.move_to_workspace'](full); wait(); is(full, 9, 33, 1602, 1038)
-- Tiled windows keep their shares of the monitor in the room that is left.
local left, right = make(8, two), make(9, two)
actions.set_layout(two, 'dwindle'); assert(not left.floating and g.uses_native_layout(two))
for _, w in ipairs({ { left, 9 }, { right, 966 } }) do w[1].at, w[1].size = { x = w[2], y = 33 }, { x = 945, y = 1038 } end
actions.set_layout(two, 'beside')
assert(left.floating and left.at.x == 9 and right.at.x >= left.at.x + left.size.x and right.at.x + right.size.x <= 1611)
assert(not g.is_arranged(left))
-- Back to the plain floating layout the cells fill the monitor again.
actions.set_layout(one, 'auto'); is(full, 9, 33, 1902, 1038); is(half, 966, 33, 945, 1038); is(clear, 700, 100, 600, 500)
-- As the default it is for the workspaces nobody chose one for.
actions.set_default_layout('beside'); is(full, 9, 33, 1902, 1038); assert(g.area(A, false, { name = '9' }).width == 1602)
actions.set_default_layout('auto')
print('PASS: windows beside the desktop widget')
