-- Floating windows follow their workspace to a monitor of another size.
package.path = './?.lua;' .. package.path
local windows, monitors, spaces, handlers, timers, geometry
local function monitor(id, name, x, y, width, height, top)
    monitors[name] = { id = id, name = name, x = x, y = y, width = width, height = height, scale = 1, transform = 0,
        reserved = { left = 0, top = top or 24, right = 0, bottom = 0 } }
    return monitors[name]
end
hl = { plugin = {}, dsp = { window = {} },
    get_window = function(selector) return windows[selector:gsub('^address:', '')] end,
    get_windows = function() local list = {}; for _, w in pairs(windows) do list[#list + 1] = w end; return list end,
    get_monitors = function() local list = {}; for _, m in pairs(monitors) do list[#list + 1] = m end; return list end,
    get_workspaces = function() local list = {}; for _, s in pairs(spaces) do list[#list + 1] = s end; return list end,
    get_config = function(key) return key == 'general:border_size' and 1 or 0 end,
    exec_scheduled_prop_refresh_immediately = function() end,
    window_rule = function() end,
    on = function(event, handler) handlers[event] = handler end,
    timer = function(run, options)
        local timer = { run = run, on = true, once = options.type == 'oneshot', set_enabled = function(self, on) self.on = on end }
        timers[#timers + 1] = timer
        return timer
    end,
}
for _, name in ipairs({ 'fullscreen_state', 'float', 'resize', 'move', 'set_prop', 'alter_zorder', 'tag' }) do
    hl.dsp.window[name] = function(args) return { name = name, args = args } end
end
function hl.dispatch(op)
    local a, w = op.args, hl.get_window(op.args.window)
    if op.name == 'resize' then w.size = { x = a.x, y = a.y }
    elseif op.name == 'move' then w.at = { x = a.x, y = a.y }
    elseif op.name == 'fullscreen_state' then w.fullscreen, w.fullscreen_client = a.internal, a.client
    elseif op.name == 'tag' then
        local tags = {}
        for _, tag in ipairs(w.tags) do if tag ~= a.tag:sub(2) then tags[#tags + 1] = tag end end
        if a.tag:sub(1, 1) == '+' then tags[#tags + 1] = a.tag:sub(2) end
        w.tags = tags
    end
end
package.loaded['config.window_actions'] = { workspace_layout = function() return 'auto' end }
local function wait(times)
    for _ = 1, times or 20 do
        local list = timers
        timers = {}
        for _, timer in ipairs(list) do
            if timer.on then
                timer.run()
                if not timer.once then timers[#timers + 1] = timer end
            end
        end
    end
end
local external, laptop
local function start()
    windows, monitors, spaces, handlers, timers = {}, {}, {}, {}, {}
    external, laptop = monitor(1, 'HDMI-A-1', 0, 0, 1920, 1080), monitor(0, 'eDP-1', 1120, 1080, 1366, 768)
    spaces['2'] = { name = '2', monitor = external }
    for _, name in ipairs({ 'window_geometry', 'window_fit' }) do package.loaded['config.' .. name] = nil end
    geometry = require('config.window_geometry')
end
local function make(address, x, y, width, height, more)
    local w = { address = address, class = 'app', pid = 100, stable_id = tonumber(address), mapped = true, floating = true, monitor = external,
        workspace = spaces['2'], tags = {}, at = { x = x, y = y }, size = { x = width, y = height }, fullscreen = 0, fullscreen_client = 0 }
    for key, value in pairs(more or {}) do w[key] = value end
    windows[address] = w
    return w
end
-- What Hyprland does: the same distance from the corner and the same pixels.
local function send(to)
    local from = spaces['2'].monitor
    spaces['2'].monitor = to
    for _, w in pairs(windows) do
        w.at = { x = w.at.x + to.x - from.x, y = w.at.y + to.y - from.y }
        w.monitor = to
    end
    handlers['workspace.move_to_monitor'](spaces['2'])
end
local function is(w, x, y, width, height)
    local got = ('%d %d %d %d'):format(w.at.x, w.at.y, w.size.x, w.size.y)
    assert(got == ('%d %d %d %d'):format(x, y, width, height), got)
end
local function inside(w)
    local a = geometry.area(w.monitor)
    assert(w.at.x >= a.x and w.at.y >= a.y and w.at.x + w.size.x <= a.x + a.width and w.at.y + w.size.y <= a.y + a.height)
end

-- Unplugged: Snap cells fill the same zone and free windows the same share; plugged again, all as before.
start()
local whole, half = make('1', 0, 0, 900, 700), make('2', 0, 0, 900, 700)
geometry.snap(whole, external, 0, 0, 1, 1); geometry.snap(half, external, 0.5, 0, 0.5, 1)
local free, small = make('3', 800, 300, 1000, 700), make('4', 1500, 900, 400, 150)
local dialog = make('5', 700, 300, 500, 400, { tags = { 'geometry-auxiliary' } })
wait(1)
require('config.window_fit').setup()
local function before() is(whole, 9, 33, 1902, 1038); is(half, 966, 33, 945, 1038); is(free, 800, 300, 1000, 700); is(small, 1500, 900, 400, 150); is(dialog, 700, 300, 500, 400) end
before()
send(laptop); monitors['HDMI-A-1'] = nil; wait()
is(whole, 1129, 1113, 1348, 726); is(half, 1809, 1113, 668, 726)
assert(free.size.x == 709 and free.size.y == 490 and small.size.x == 400 and small.size.y == 150 and dialog.size.x == 500 and dialog.size.y == 400)
for _, w in pairs(windows) do inside(w) end
monitors['HDMI-A-1'] = external; send(external); wait(); before()
-- Several changes in a row, some before the windows settle.
for _, pause in ipairs({ 0, 1, 2, 3 }) do send(laptop); wait(pause); send(external); wait(pause); send(laptop); wait(pause); send(external); wait(); before() end
-- The bar of the monitor just connected takes its place later.
send(laptop); wait(); external.reserved.top = 0; send(external); wait(3)
is(whole, 9, 9, 1902, 1062); external.reserved.top = 24; wait(3); before()
wait(); assert(#timers == 0 or not timers[1].on, 'It stops looking')

-- One the user moved meanwhile keeps its new share instead.
send(laptop); wait(); free.at, free.size = { x = 1129, y = 1113 }, { x = 674, y = 363 }; send(external); wait()
is(free, 9, 33, 951, 519)

-- Fullscreen stays, and its frame is fitted when it leaves.
start()
local film = make('1', 0, 0, 1920, 1080, { fullscreen = 2, fullscreen_client = 2 })
require('config.window_fit').setup()
send(laptop); wait(); assert(film.fullscreen == 2 and film.size.x == 1920)
film.fullscreen, film.fullscreen_client, film.size = 0, 0, { x = 1500, y = 800 }
handlers['window.fullscreen'](film); wait(); inside(film)

-- Maximised: still offers to restore, to a frame that fits.
start()
local app = make('1', 100, 100, 1200, 800)
geometry.maximize(app, true); wait(1)
require('config.window_fit').setup()
send(laptop); wait()
is(app, 1129, 1113, 1348, 726); assert(app.fullscreen_client == 1)
geometry.maximize(app, false); inside(app); assert(app.size.x == 850 and app.size.y == 560, app.size.x)

-- Pinned to the laptop: Hyprland pushes it off the screen when its workspace arrives.
start()
local pinned = make('1', 1700, 1365, 560, 320, { pinned = true, monitor = laptop })
require('config.window_fit').setup()
send(laptop); wait(); is(pinned, 1700, 1365, 560, 320)

-- Tiled windows and the dock's parking are left to others.
start()
local tiled = make('1', 0, 24, 1920, 1056, { floating = false })
require('config.window_fit').setup()
send(laptop); wait(); assert(tiled.size.x == 1920)
spaces['2'].name = 'special:quickshell-dock'; timers = {}; tiled.floating = true
handlers['workspace.created'](); send(external); assert(#timers == 0)

-- One window sent with a shortcut; the others stay.
start()
spaces['K:extra'] = { name = 'K:extra', monitor = laptop }; spaces['3'] = { name = '3', monitor = external }
local sent, stays = make('1', 800, 300, 1000, 700), make('2', 100, 100, 1200, 800)
local active = sent
hl.get_active_window = function() return active end
hl.dsp.window.move = function(args) return { name = args.workspace and 'send' or 'move', args = args } end
local dispatch = hl.dispatch
function hl.dispatch(op)
    if op.name ~= 'send' then return dispatch(op) end
    if not active then return end
    local to = spaces[(tostring(op.args.workspace):gsub('^name:', ''))]
    active.at = { x = active.at.x + to.monitor.x - active.monitor.x, y = active.at.y + to.monitor.y - active.monitor.y }
    active.workspace, active.monitor = to, to.monitor
    if active.fullscreen == 0 then active.fullscreen_client = 1 - active.fullscreen_client end -- as Hyprland does
end
local fit = require('config.window_fit')
fit.setup()
fit.send('name:K:extra'); wait()
inside(sent); assert(sent.size.x == 709 and sent.size.y == 490 and sent.fullscreen_client == 0); is(stays, 100, 100, 1200, 800)
fit.send(2); wait(); is(sent, 800, 300, 1000, 700)
fit.send('name:K:extra'); fit.send(2); fit.send('name:K:extra'); wait(1); fit.send(3); wait(); is(sent, 800, 300, 1000, 700)
timers = {}; fit.send(2); assert(#timers == 0 and sent.fullscreen_client == 0); is(sent, 800, 300, 1000, 700)
geometry.maximize(sent, true); wait(1); fit.send('name:K:extra'); wait()
is(sent, 1129, 1113, 1348, 726); assert(sent.fullscreen_client == 1)
geometry.maximize(sent, false); assert(sent.size.x == 709 and sent.size.y == 490, 'It restores its own frame')
-- In fullscreen: fitted from its own frame when it leaves.
active = stays; stays.fullscreen, stays.fullscreen_client, stays.at, stays.size = 2, 2, { x = 0, y = 0 }, { x = 1920, y = 1080 }
fit.send('name:K:extra'); wait(); assert(stays.fullscreen == 2 and stays.size.x == 1920)
stays.fullscreen, stays.fullscreen_client, stays.at, stays.size = 0, 0, { x = 1220, y = 1180 }, { x = 1200, y = 800 }
handlers['window.fullscreen'](stays); wait(); inside(stays); assert(stays.size.x == 850)
active = nil; fit.send(2)
print('ok')
