-- The layout chosen for each workspace outlives a reload of the configuration, which starts Lua again.
package.path = './?.lua;' .. package.path
local rules, monitor = {}, { id = 1, name = 'A', width = 1920, height = 1080, scale = 1, transform = 0, x = 0, y = 0,
    reserved = { left = 0, top = 24, right = 0, bottom = 0 } }
local function refresh() end
hl = { plugin = {}, dsp = { window = {}, event = function(data) return { event = data } end }, dispatch = refresh, on = refresh,
    window_rule = refresh, config = refresh, exec_scheduled_prop_refresh_immediately = refresh,
    get_window = refresh, get_windows = function() return {} end, get_config = function() return 0 end,
    timer = function() return { set_enabled = refresh } end,
    workspace_rule = function(spec) rules[#rules + 1] = spec.workspace .. '=' .. spec.layout; return { set_enabled = refresh } end }
local path = os.tmpname()
local function start(file)
    for name in pairs(package.loaded) do if name:match('^config%.') then package.loaded[name] = nil end end
    rules = {}
    require('config.workspace_modes').path = file
    local actions = require('config.window_actions')
    actions.set_default_layout('auto'); actions.restore_layouts(); table.sort(rules)
    return actions
end
local function space(name) return { name = name, monitor = monitor } end

os.remove(path)
local actions = start(path); assert(actions.chosen() == '' and #rules == 0)
actions.set_layout(space('K:extra'), 'beside'); actions.set_layout(space('5'), 'scrolling')
actions.set_layout(space('name with spaces'), 'master'); actions.set_layout(space('special:notes'), 'dwindle')
actions.set_layout(space('5'), 'monocle')
local chosen = actions.chosen()
actions = start(path)
assert(actions.chosen() == chosen, actions.chosen())
assert(actions.workspace_layout(space('K:extra')) == 'beside' and actions.uses_native(space('5')) and actions.workspace_layout(space('6')) == 'auto')
-- The native ones are Hyprland's rules, which the reload cleared.
assert(table.concat(rules, ' ') == '5=monocle name:name with spaces=master special:notes=dwindle', table.concat(rules, ' '))
actions.set_layout(space('5'), 'auto'); actions = start(path)
assert(not actions.uses_native(space('5')) and #rules == 2)
-- What cannot be read is as if nobody had chosen.
local file = io.open(path, 'w'); file:write('nonsense 5\nbeside\n\nbeside 7\n'); file:close()
assert(start(path).chosen() == 'beside 7')
os.remove(path)
assert(start('/nonexistent/folder/file').chosen() == '')
actions = require('config.window_actions'); actions.set_layout(space('5'), 'master'); assert(actions.uses_native(space('5')))
-- Outside Hyprland, as here, the session of the user is not touched.
assert(start(nil).chosen() == '')
print('PASS: layouts chosen for each workspace are kept')
