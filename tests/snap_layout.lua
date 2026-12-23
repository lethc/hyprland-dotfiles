-- Dropping a window on a Snap zone moves, in one step, every window with a single possible place.
package.path = './?.lua;' .. package.path
local windows, calls
hl = { dsp = { window = {} }, exec_scheduled_prop_refresh_immediately = function() end,
    get_window = function(selector) for _, w in ipairs(windows) do if 'address:' .. w.address == selector then return w end end end,
    get_windows = function() return windows end,
    get_monitor = function(name) return ({ A = { id = 1, name = 'A' }, B = { id = 0, name = 'B' } })[name] end,
    dispatch = function(op) calls[#calls + 1] = op.name .. ' ' .. op.args.window
        if op.name == 'move' then hl.get_window(op.args.window).monitor = hl.get_monitor(op.args.monitor) end end }
hl.dsp.focus = function(args) return { name = 'focus', args = args } end
hl.dsp.window.move = function(args) return { name = 'move', args = args } end
package.loaded['config.window_geometry'] = { snap = function(w, m, x, y, width, height)
    calls[#calls + 1] = ('snap %s %s %g %g %g %g'):format(w.address, m.name, x, y, width, height) end }
local snap = require('config.snap_layout')
local function window(address, history, more)
    local w = { address = address, pid = 100, stable_id = 'ab', mapped = true, focus_history_id = history, title = 'T' .. address,
        class = 'app', monitor = { id = 1 }, workspace = { name = '2' }, at = { x = 8, y = 33 }, size = { x = 900, y = 700 } }
    for key, value in pairs(more or {}) do w[key] = value end
    return w
end
local stacked = { { 0, 0, 1, .5 }, { 0, .5, 1, .5 } }
local function drop(list, zone, zones, more)
    windows, calls = list, {}
    local request = { address = '0xa', pid = 100, stable = 0xab, monitor = 'A', zone = zone, zones = zones }
    for key, value in pairs(more or {}) do request[key] = value end
    return snap.drop(request), table.concat(calls, '|')
end
local function same(got, expected) assert(got == expected, tostring(got) .. '\n expected ' .. expected) end

-- Two windows, one above the other: the other one goes along and the dragged one keeps the focus.
local result, done = drop({ window('0xa', 1), window('0xb', 0) }, stacked[2], stacked)
same(result, '{"ok":true}')
same(done, 'snap 0xb A 0 0 1 0.5|snap 0xa A 0 0.5 1 0.5|focus address:0xa')
-- Whatever cannot be used is not counted.
local skipped = { window('0xa', 0), window('0xb', 1), window('0xc', 2, { pinned = true }), window('0xd', 3, { hidden = true }),
    window('0xe', 4, { workspace = { name = '3' } }), window('0xf', 5, { monitor = { id = 0 } }), window('0x1', 6, { accepts_input = false }) }
result, done = drop(skipped, stacked[1], stacked)
same(done, 'snap 0xb A 0 0.5 1 0.5|snap 0xa A 0 0 1 0.5|focus address:0xa')
-- With something to choose only the dragged one moves, and the choices come back, the last used first.
result, done = drop({ window('0xc', 2, { title = 'a "b"\\\n' }), window('0xa', 0), window('0xb', 1) }, stacked[1], stacked)
same(done, 'snap 0xa A 0 0 1 0.5|focus address:0xa')
assert(result:find('"ok":true', 1, true) and result:find('"anchorRect":[0,0,1,0.5]', 1, true) and result:find('"stableId":171', 1, true))
assert(result:find('"at":[8,33]', 1, true) and result:find('"size":[900,700]', 1, true) and result:find('"workspace":"2"', 1, true))
assert(result:find('0xb', 1, true) < result:find('0xc', 1, true)); assert(result:find([[a \u0022b\u0022\u005c\u000a]], 1, true))
local thirds = { { 0, 0, 1 / 3, 1 }, { 1 / 3, 0, 1 / 3, 1 }, { 2 / 3, 0, 1 / 3, 1 } }
result, done = drop({ window('0xa', 0), window('0xb', 1) }, thirds[1], thirds)
assert(result:find('"context"', 1, true) and not done:find('snap 0xb', 1, true))
-- Alone, or filling the screen.
same(drop({ window('0xa', 0) }, stacked[1], stacked), '{"ok":true}')
same(drop({ window('0xa', 0), window('0xb', 1) }, { 0, 0, 1, 1 }, { { 0, 0, 1, 1 } }), '{"ok":true}')
-- To another monitor, with the windows that are there.
result, done = drop({ window('0xa', 0, { monitor = { id = 0 } }), window('0xb', 1) }, stacked[1], stacked)
same(done, 'move address:0xa|snap 0xb A 0 0.5 1 0.5|snap 0xa A 0 0 1 0.5|focus address:0xa')
-- Another window, or none.
for _, case in ipairs({ { window('0xa', 0, { pid = 101 }) }, { window('0xa', 0, { stable_id = 'ac' }) }, { window('0xa', 0, { hidden = true }) },
    { window('0xa', 0, { workspace = { name = 'special:quickshell-dock' } }) }, {} }) do
    result, done = drop(case, stacked[1], stacked)
    assert(result:find('"ok":false', 1, true) and done == '')
end
result, done = drop({ window('0xa', 0) }, stacked[1], stacked, { monitor = 'gone' })
assert(result:find('"ok":false', 1, true) and done == '')
-- The stable id may also be a number.
same(drop({ window('0xa', 0, { stable_id = 0xab }) }, stacked[1], stacked), '{"ok":true}')
print('ok')
