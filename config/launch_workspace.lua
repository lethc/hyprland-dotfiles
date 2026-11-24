-- i3 style: an app you launch (search, dock or an app keybind) opens in the
-- next free workspace when the current one already has windows: 1 is busy, so
-- it goes to 2; if 2 is busy too, to 3, and so on.
--
-- Launchers call expect() just before starting the app. The first top-level
-- window that opens within a few seconds is moved there. Dialogs, file
-- pickers (portals) and windows opened by other apps are never claimed, and
-- once one window was claimed the app's later windows stay where they open.
local M = {}

local desktop_style = require("config.desktop_style")
local SECONDS = 8
local pending

local function occupied()
    local used = {}
    for _, window in ipairs(hl.get_windows({ mapped = true })) do
        if window.workspace and window.workspace.name then used[window.workspace.name] = true end
    end
    return used
end

-- The workspace a launch should go to, or nil to open where you are.
function M.target()
    if hl.get_active_special_workspace() then return nil end
    local workspace = hl.get_active_workspace()
    local name = workspace and tostring(workspace.name) or ""
    if not name:match("^%d+$") then return nil end
    local used = occupied()
    if not used[name] then return nil end
    local next_free = tonumber(name) + 1
    while used[tostring(next_free)] do next_free = next_free + 1 end
    return next_free
end

function M.expect()
    if not desktop_style.i3 then
        pending = nil
        return
    end
    local target = M.target()
    pending = target and { workspace = target, deadline = os.time() + SECONDS } or nil
end

-- For keybinds: remember the launch, then start the command.
function M.exec(command)
    M.expect()
    hl.exec_cmd(command)
end

-- Called when a window opens. Returns true when it moved the window.
function M.claim(window, auxiliary)
    if not pending then return false end
    if os.time() > pending.deadline then
        pending = nil
        return false
    end
    if auxiliary or not window or not window.address then return false end
    local target = pending.workspace
    pending = nil
    hl.dispatch(hl.dsp.window.move({ window = "address:" .. window.address, workspace = target, follow = true }))
    return true
end

return M
