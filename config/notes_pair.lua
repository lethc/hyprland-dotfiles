local config = require("config.variable")
local geometry = require("config.window_geometry")

local notes_pair = {}
local pair_space = "special:" .. config.special_notes_pair
local prefix = "notes-prefix"
local launching = {}

-- Give this Television window its own identity so it can be reused separately.
local commands = {
    television = [[exec kitty --class notes-pair-tv --title editor --directory "$HOME/Home" zsh -ic 'tv notes']],
    obsidian = "exec obsidian",
}

local function app_for(window)
    for _, class in ipairs({ window.class or "", window.initial_class or "" }) do
        class = class:lower()
        if class == "notes-pair-tv" then return "television" end
        if class == "obsidian" or class == "md.obsidian.obsidian" then return "obsidian" end
    end
end

local function arrange(window)
    geometry.cancel_pending(window)
    local selector = "address:" .. window.address
    if window.fullscreen ~= 0 then
        hl.dispatch(hl.dsp.window.fullscreen_state({ window = selector, internal = 0, client = 0 }))
    end
    if window.workspace.name ~= pair_space then
        hl.dispatch(hl.dsp.window.move({ window = selector, workspace = pair_space, follow = false }))
    end
    if window.floating then
        hl.dispatch(hl.dsp.window.float({ window = selector, action = "disable" }))
    end
end

local function find_app(app)
    local existing
    for _, window in ipairs(hl.get_windows({ mapped = true })) do
        if app_for(window) == app and window.workspace
            and geometry.can_manage(window, true) and not geometry.auxiliary(window) then
            if window.workspace.name == pair_space then return window end
            if not existing or (window.focus_history_id or math.huge) < (existing.focus_history_id or math.huge) then
                existing = window
            end
        end
    end
    return existing
end

local function open_app(app)
    local window = find_app(app)
    if window then
        arrange(window)
    elseif not launching[app] then
        launching[app] = hl.timer(function()
            launching[app] = nil
        end, { timeout = 10000, type = "oneshot" })
        hl.exec_cmd(commands[app], { workspace = pair_space .. " silent", float = false })
    end
end

-- A running Obsidian process can open its window independently of the launcher PID.
hl.on("window.open", function(window)
    local app = app_for(window)
    if not app or not launching[app] or not window.workspace or geometry.auxiliary(window) then return end
    launching[app]:set_enabled(false)
    launching[app] = nil
    arrange(window)
end)

function notes_pair.toggle()
    local active = hl.get_active_special_workspace()
    hl.dispatch(hl.dsp.workspace.toggle_special(config.special_notes_pair))
    if active and active.name == pair_space then return end
    open_app("television")
    open_app("obsidian")
end

local pending_press

function notes_pair.begin()
    local press = {}
    pending_press = press
    hl.dispatch(hl.dsp.submap(prefix))
    hl.timer(function()
        if pending_press ~= press then return end
        pending_press = nil
        if hl.get_current_submap() == prefix then
            hl.dispatch(hl.dsp.submap("reset"))
            hl.dispatch(hl.dsp.workspace.toggle_special(config.special_workspace1))
        end
    end, { timeout = 400, type = "oneshot" })
end

hl.define_submap(prefix, function()
    local function finish()
        pending_press = nil
        hl.dispatch(hl.dsp.submap("reset"))
    end
    local function open()
        finish()
        notes_pair.toggle()
    end
    hl.bind("N", open)
    hl.bind(config.main_mod .. " + N", open)
    hl.bind("Escape", finish)
    hl.bind(config.main_mod .. " + Escape", finish)
end)

return notes_pair
