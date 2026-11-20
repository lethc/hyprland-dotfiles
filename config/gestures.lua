local geometry = require("config.window_geometry")
local ipc = "quickshell ipc -p ~/.config/quickshell call "

local function command(request)
    return function() hl.exec_cmd(ipc .. request) end
end

local function focus(direction)
    return function() hl.dispatch(hl.dsp.focus({ direction = direction })) end
end

local actions = {
    workspace = "workspace",
    windows = command("launcher windows"),
    search = command("launcher toggle"),
    clipboard = command("search open clipboard"),
    settings = command("settings toggle"),
    ticktick = command("ticktick toggle"),
    minimize = command("dock minimizeActive"),
    center = function() geometry.center(hl.get_active_window()) end,
    snap = function()
        local window = hl.get_active_window()
        if window then
            geometry.snap(window, window.monitor, 0, 0, 1, 1)
        end
    end,
    focus_left = focus("left"),
    focus_right = focus("right"),
}

-- These slots intentionally avoid overlapping directions for the same modifier.
local slots = {
    three_horizontal = {fingers = 3, direction = "horizontal", default = "workspace"},
    three_up = {fingers = 3, direction = "up", default = "windows"},
    three_down = {fingers = 3, direction = "down", default = "search"},
    four_up = {fingers = 4, direction = "up", default = "snap"},
    four_down = {fingers = 4, direction = "down", default = "minimize"},
    four_pinch = {fingers = 4, direction = "pinchin", default = "center"},
    super_left = {fingers = 3, direction = "left", mods = "SUPER", default = "focus_left"},
    super_right = {fingers = 3, direction = "right", mods = "SUPER", default = "focus_right"},
}

local M = {}
local registered = {}

local function valid(key, action)
    return slots[key] and type(action) == "string"
        and (action == "disabled" or actions[action] ~= nil)
        and (action ~= "workspace" or key == "three_horizontal")
end

local function register(slot, action)
    hl.gesture({fingers = slot.fingers, direction = slot.direction, mods = slot.mods, action = action})
end

function M.set(key, action)
    assert(valid(key, action), "Invalid trackpad gesture or action")
    local previous = registered[key]
    if previous == action then return end
    local slot = slots[key]
    if previous and previous ~= "disabled" then
        register(slot, "unset")
    end
    if action ~= "disabled" then
        register(slot, actions[action])
    end
    registered[key] = action
end

function M.setup()
    local state = require("config.user_settings").state()
    local saved = state and type(state.gestureActions) == "table" and state.gestureActions or {}
    for key, slot in pairs(slots) do
        local action = saved[key]
        M.set(key, valid(key, action) and action or slot.default)
    end
end

return M
