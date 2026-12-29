-- The strip of workspaces: the floating windows make way for it and those dropped on it are sent.
package.path = './?.lua;' .. package.path
local windows, timers, layers = {}, {}, {}
local A = { id = 1, name = 'A', width = 1920, height = 1080, scale = 1, transform = 0, x = 0, y = 0,
    reserved = { left = 0, top = 24, right = 0, bottom = 0 } }
local B = { id = 0, name = 'B', width = 1366, height = 768, scale = 1, transform = 0, x = 1920, y = 0,
    reserved = { left = 0, top = 24, right = 0, bottom = 0 } }
local spaces = {}
hl = { plugin = {}, dsp = { window = {}, event = function() return { name = 'event' } end }, window_rule = function() end,
    get_window = function(s) return windows[s:gsub('^address:', '')] end,
    get_windows = function() local list = {}; for _, w in pairs(windows) do list[#list + 1] = w end; return list end,
    get_monitor = function(name) return name == 'A' and A or name == 'B' and B or nil end,
    get_layers = function(filter) return layers[filter.monitor] and { {} } or {} end,
    get_config = function(k) return k == 'general:border_size' and 1 or 0 end, config = function() end,
    timer = function(run) timers[#timers + 1] = run; return { set_enabled = function() end } end, on = function() end,
    exec_scheduled_prop_refresh_immediately = function() end,
    workspace_rule = function() return { set_enabled = function() end } end }
for _, name in ipairs({ 'fullscreen_state', 'float', 'resize', 'move', 'set_prop', 'alter_zorder', 'tag', 'fullscreen' }) do
    hl.dsp.window[name] = function(a) return { name = name, args = a } end
end
function hl.dispatch(op)
    if op.name == 'event' then return end
    local a, w = op.args, hl.get_window(op.args.window)
    if op.name == 'resize' then w.size = { x = a.x, y = a.y }
    elseif op.name == 'move' and a.workspace then
        assert(a.follow == false)
        local name = type(a.workspace) == 'string' and a.workspace:gsub('^name:', '') or tostring(a.workspace)
        w.workspace = spaces[name]; w.monitor = w.workspace.monitor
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
local g, actions, strip = require('config.window_geometry'), require('config.window_actions'), require('config.stage_strip')
actions.set_default_layout('auto')
spaces = { ['1'] = { name = '1', monitor = A }, ['2'] = { name = '2', monitor = A }, ['3'] = { name = '3', monitor = B }, ['K:x'] = { name = 'K:x', monitor = A } }
local function make(id, workspace, x, y, width, height)
    local w = { address = tostring(id), pid = 100 + id, stable_id = ('%x'):format(id), class = 'app', mapped = true, monitor = workspace.monitor,
        workspace = workspace, tags = {}, at = { x = x, y = y }, size = { x = width, y = height }, floating = true, fullscreen = 0, fullscreen_client = 0 }
    windows[w.address] = w
    return w
end
local function is(w, x, y, width, height)
    local got = ('%d %d %d %d'):format(w.at.x, w.at.y, w.size.x, w.size.y)
    assert(got == ('%d %d %d %d'):format(x, y, width, height), got .. debug.traceback())
end
local function wait() local list = timers; timers = {}; for _, run in ipairs(list) do run() end end
local function fixed(monitor, left) layers[monitor.name] = left > 0 or nil; monitor.reserved.left = left end

local full, under, clear, hidden, away = make(1, spaces['1'], 0, 0, 1, 1), make(2, spaces['1'], 40, 200, 600, 400),
    make(3, spaces['1'], 700, 200, 600, 400), make(4, spaces['2'], 20, 300, 500, 300), make(5, spaces['3'], 1930, 100, 600, 400)
g.snap(full, A, 0, 0, 1, 1); is(full, 9, 33, 1902, 1038)
-- The first message after a reload says how things are: nothing moves.
strip.update({}); wait(); is(under, 40, 200, 600, 400)
-- The windows wait for the layer, and then only those in the way move, on every workspace of that monitor.
strip.update({ A = { 150, 0 } }); wait(); is(full, 9, 33, 1902, 1038)
fixed(A, 150); wait()
is(full, 159, 33, 1752, 1038); is(under, 159, 200, 600, 400); is(clear, 700, 200, 600, 400); is(hidden, 159, 300, 500, 300); is(away, 1930, 100, 600, 400)
-- Off again: what fills the monitor fills it all.
strip.update({}); fixed(A, 0); wait(); is(full, 9, 33, 1902, 1038); is(under, 159, 200, 600, 400)
-- Off and on before the layer follows is no change.
strip.update({ A = { 150, 0 } }); strip.update({}); wait(); wait(); is(full, 9, 33, 1902, 1038)

local bridge = { rebase_drag = function() end }
local function drag(w, x, y)
    local function state() return { address = w.address, pid = w.pid, stable_id = tonumber(w.stable_id, 16), x = w.at.x + 5, y = w.at.y + 5, moved = true } end
    g.update_drag(state(), bridge); w.at = { x = x, y = y }; g.update_drag(state(), bridge)
end
local function send(w, workspace) return strip.send({ address = w.address, pid = w.pid, stable = tonumber(w.stable_id, 16), workspace = workspace }) end
g.restore_steps = 0
-- A free one goes back to where it was dragged from, and the end of the drag does not move it.
drag(clear, -200, 500); assert(send(clear, 2) == 'ok'); g.update_drag(nil, bridge)
assert(clear.workspace.name == '2'); is(clear, 700, 200, 600, 400)
-- One in a Snap cell takes the same cell there.
drag(full, -300, 500); assert(send(full, 'name:K:x') == 'ok'); g.update_drag(nil, bridge)
assert(full.workspace.name == 'K:x'); is(full, 9, 33, 1902, 1038)
-- From another monitor there is no such place: only inside.
drag(under, 1800, 300); under.monitor, under.workspace = B, spaces['3']; assert(send(under, 3) == 'ok'); g.update_drag(nil, bridge)
assert(under.at.x >= 1929 and under.at.x + under.size.x <= 1920 + 1366 - 9)
-- Tiled ones are only sent; another window with that address, or a pinned one, is not.
actions.set_layout(spaces['2'], 'dwindle')
local tiled = make(6, spaces['1'], 300, 300, 400, 300); drag(tiled, 0, 400); tiled.floating = false
assert(send(tiled, 2) == 'ok' and tiled.workspace.name == '2' and not tiled.floating); is(tiled, 0, 400, 400, 300); g.update_drag(nil, bridge)
assert(strip.send({ address = '4', pid = 1, stable = 4, workspace = 1 }) == 'gone' and hidden.workspace.name == '2')
hidden.pinned = true; assert(send(hidden, 1) == 'gone'); assert(send({ address = 'none', pid = 1, stable_id = '1' }, 1) == 'gone')
print('PASS: strip of workspaces')
