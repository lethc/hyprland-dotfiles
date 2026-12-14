local config = require("config.variable")
local geometry = require("config.window_geometry")

local notes_pair = {}
local pair_space = "special:" .. config.special_notes_pair
local parked_space = pair_space .. "-inactive"
local launching = {}
local selected

-- Give this Television window its own identity so it can be reused separately.
local commands = {
    television = [[exec foot --app-id notes-pair-tv --title editor --working-directory "$HOME/Home" zsh -ic 'tv notes']],
    search = [[exec foot --app-id notes-pair-search --title editor --working-directory "$HOME/Home" zsh -ic 'tv rg --layout portrait --exact']],
    obsidian = "exec obsidian",
}

local function app_for(window)
    for _, class in ipairs({ window.class or "", window.initial_class or "" }) do
        class = class:lower()
        if class == "notes-pair-tv" then return "television" end
        if class == "notes-pair-search" then return "search" end
        if class == "obsidian" or class == "md.obsidian.obsidian" then return "obsidian" end
    end
end

local function arrange(window, workspace)
    geometry.cancel_pending(window)
    local selector = "address:" .. window.address
    if window.fullscreen ~= 0 then
        hl.dispatch(hl.dsp.window.fullscreen_state({ window = selector, internal = 0, client = 0 }))
    end
    if window.workspace.name ~= workspace then
        hl.dispatch(hl.dsp.window.move({ window = selector, workspace = workspace, follow = false }))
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

-- Whether Neovim runs under a terminal. When unsure, say yes: closing it then
-- would lose unsaved changes.
local function editing(pid)
    local function read(path)
        local file = io.open(path, "r")
        if not file then return end
        local text = file:read("*a")
        file:close()
        return text
    end
    local function search(parent)
        local children = read(("/proc/%d/task/%d/children"):format(parent, parent))
        for child in (children or ""):gmatch("%d+") do
            if read("/proc/" .. child .. "/comm") == "nvim\n" or search(tonumber(child)) then return true end
        end
        return false
    end
    if not pid or not read(("/proc/%d/task/%d/children"):format(pid, pid)) then return true end
    return search(pid)
end

-- Both searches share one place. A picker holds nothing, so the other one
-- replaces it; a terminal already editing a note is only put aside.
local function retire(window)
    if editing(window.pid) then
        arrange(window, parked_space)
    else
        hl.dispatch(hl.dsp.window.close({ window = "address:" .. window.address }))
    end
end

local function retire_app(app)
    for _, window in ipairs(hl.get_windows({ mapped = true })) do
        local space = window.workspace and window.workspace.name
        if app_for(window) == app and (space == pair_space or space == parked_space) then
            retire(window)
        end
    end
end

local function open_app(app)
    local window = find_app(app)
    if window then
        arrange(window, pair_space)
    elseif not launching[app] then
        launching[app] = hl.timer(function()
            launching[app] = nil
        end, { timeout = 10000, type = "oneshot" })
        hl.exec_cmd(commands[app], { workspace = pair_space .. " silent", float = false })
    end
end

local function pair_visible()
    local active = hl.get_active_special_workspace()
    return active and active.name == pair_space
end

-- The search already in the pair, or still on its way there.
local function occupant()
    for _, app in ipairs({ "search", "television" }) do
        local window = find_app(app)
        if window and window.workspace.name == pair_space then return app end
    end
    if selected and launching[selected] then return selected end
end

local function set_split()
    if not pair_visible() then return end
    local terminal = find_app(selected)
    local obsidian = find_app("obsidian")
    if not terminal or not obsidian or terminal.floating or obsidian.floating
        or terminal.workspace.name ~= pair_space or obsidian.workspace.name ~= pair_space then return end
    hl.dispatch(hl.dsp.focus({ window = "address:" .. terminal.address }))
    local focused = hl.get_active_window()
    if not focused or focused.address ~= terminal.address then return end
    hl.dispatch(hl.dsp.layout("swapwithmaster master ignoremaster"))
    hl.dispatch(hl.dsp.layout("mfact exact 0.55"))
end

-- A running Obsidian process can open its window independently of the launcher PID.
hl.on("window.open", function(window)
    local app = app_for(window)
    if not app or not launching[app] or not window.workspace or geometry.auxiliary(window) then return end
    launching[app]:set_enabled(false)
    launching[app] = nil
    if app == "obsidian" or app == selected then
        arrange(window, pair_space)
    else
        retire(window) -- The other shortcut was pressed while this one started.
    end
    set_split()
end)

function notes_pair.open(mode)
    if mode ~= "television" and mode ~= "search" then return end
    -- SUPER + C shows and hides whichever search is there; it only starts the
    -- file picker when there is none. SUPER + SHIFT + C brings in the text
    -- search, or hides it when it is already showing.
    local toggle_only = mode == "television"
    if pair_visible() then
        if toggle_only or selected == mode then
            hl.dispatch(hl.dsp.workspace.toggle_special(config.special_notes_pair))
            return
        end
    else
        hl.dispatch(hl.dsp.workspace.toggle_special(config.special_notes_pair))
        if toggle_only then mode = occupant() or mode end
    end
    selected = mode

    retire_app(mode == "television" and "search" or "television")
    open_app(mode)
    open_app("obsidian")
    set_split()
end

return notes_pair
