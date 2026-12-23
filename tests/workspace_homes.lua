-- With the external monitor connected, the laptop keeps only its extra workspaces.
package.path = './?.lua;' .. package.path
package.loaded['config.variable'] = { external_monitor = 'HDMI-A-1', laptop_monitor = 'eDP-1' }
local monitors, spaces, focused, rules, handlers, timers, log
local function space(name, monitor, special)
    spaces[#spaces + 1] = { name = name, monitor = monitors[monitor], special = special or false }
    return spaces[#spaces]
end
local function find(selector)
    for _, item in ipairs(spaces) do
        if (item.name:match('^%d+$') and item.name or 'name:' .. item.name) == selector then return item end
    end
end
hl = {
    dsp = {
        focus = function(spec) return function()
            log[#log + 1] = 'focus ' .. spec.workspace
            assert(spec.on_current_monitor == nil)
            local item = find(spec.workspace) or space(spec.workspace:gsub('^name:', ''), 'eDP-1')
            item.monitor.active_workspace, focused = item, item.monitor
        end end,
        workspace = { move = function(spec) return function()
            log[#log + 1] = 'move ' .. spec.workspace .. ' ' .. spec.monitor
            find(spec.workspace).monitor = monitors[spec.monitor]
        end end },
    },
    dispatch = function(run) run() end,
    get_monitor = function(name) return monitors[name] end,
    get_workspaces = function() return spaces end,
    get_workspace = find,
    workspace_rule = function(rule) rules[rule.workspace] = rule.monitor end,
    on = function(event, handler) handlers[event] = handler end,
    timer = function(run, options)
        assert(options.type == 'oneshot')
        local timer = { run = run, on = true, set_enabled = function(self, on) self.on = on end }
        timers[#timers + 1] = timer
        return timer
    end,
}
local homes
local function start()
    monitors = { ['eDP-1'] = { name = 'eDP-1' } }
    spaces, rules, handlers, timers, log, focused = {}, {}, {}, {}, {}, monitors['eDP-1']
    package.loaded['config.workspace_homes'] = nil
    homes = require('config.workspace_homes')
    homes.setup()
end
local function connect(shown)
    -- What Hyprland does by itself: the news, then its own moves, then the monitor is there.
    monitors['HDMI-A-1'] = { name = 'HDMI-A-1' }
    handlers['monitor.layout_changed']()
    for _, item in ipairs(spaces) do if rules[item.name] then item.monitor = monitors[rules[item.name]] end end
    monitors['eDP-1'].active_workspace = find('name:' .. shown)
    monitors['HDMI-A-1'].active_workspace = space('1', 'HDMI-A-1')
    handlers['monitor.layout_changed']()
    handlers['monitor.added'](monitors['HDMI-A-1'])
    for _, timer in ipairs(timers) do if timer.on then timer.run() end end
    timers = {}
end
local function on(monitor)
    local names = {}
    for _, item in ipairs(spaces) do if item.monitor.name == monitor then names[#names + 1] = item.name end end
    table.sort(names)
    return table.concat(names, ' ')
end

-- 1 and 4 have their own rule in config/workspace.lua.
start()
for _, i in ipairs({ 2, 3, 5, 6, 7, 8, 9, 10 }) do assert(rules[tostring(i)] == 'HDMI-A-1', i) end
assert(rules['1'] == nil and rules['4'] == nil)

-- The numbered ones and any other leave; what was in use is still in sight.
space('2', 'eDP-1'); space('K:extra', 'eDP-1'); space('web', 'eDP-1'); space('special:notes', 'eDP-1', true)
monitors['eDP-1'].active_workspace = space('3', 'eDP-1')
connect('K:extra')
assert(on('eDP-1') == 'K:extra special:notes', on('eDP-1'))
assert(on('HDMI-A-1') == '1 2 3 web', on('HDMI-A-1'))
assert(monitors['HDMI-A-1'].active_workspace.name == '3' and focused.name == 'HDMI-A-1')

-- One without a rule is still shown on the laptop when Hyprland is done.
start()
space('K:extra', 'eDP-1')
monitors['eDP-1'].active_workspace = space('web', 'eDP-1')
connect('web')
assert(on('eDP-1') == 'K:extra' and monitors['eDP-1'].active_workspace.name == 'K:extra')
assert(monitors['HDMI-A-1'].active_workspace.name == 'web')

-- Working in an extra one: nothing changes in front of the user.
start()
space('2', 'eDP-1')
monitors['eDP-1'].active_workspace = space('K:extra', 'eDP-1')
connect('K:extra')
assert(#log == 0 and focused.name == 'eDP-1' and on('HDMI-A-1') == '1 2')

-- Another monitor, or the laptop's own, moves nothing.
start()
handlers['monitor.added']({ name = 'DP-9' }); handlers['monitor.added'](monitors['eDP-1'])
assert(#timers == 0)
homes.gather('3')
assert(#log == 0)
print('ok')
