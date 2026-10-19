-- Select from compositor focus history, never the global "previous" workspace.
local actions = {}
local parking = "special:quickshell-dock"

local function usable(window, monitor)
    return window and window.mapped and not window.hidden and window.accepts_input ~= false
        and window.workspace and window.workspace.name ~= parking
        and window.monitor and window.monitor.id == monitor.id
        and type(window.address) == "string" and window.address:gsub("^0x", ""):match("^[%da-fA-F]+$")
        and type(window.pid) == "number" and window.pid > 0
end

function actions.choose(windows, active, monitor, workspace, workspace_only)
    local same, other
    local function newer(window, previous)
        return not previous or window.focus_history_id < previous.focus_history_id
    end
    for _, window in ipairs(windows) do
        if usable(window, monitor) and (not active or window.address ~= active.address)
            and type(window.focus_history_id) == "number" and window.focus_history_id >= 0 then
            if workspace and (window.workspace.name == workspace.name or window.pinned) then
                if newer(window, same) then same = window end
            elseif newer(window, other) then
                other = window
            end
        end
    end
    if same then return same end
    if not workspace_only then return other end
end

function actions.switch(mode)
    local monitor = hl.get_active_monitor()
    if not monitor then return end
    -- Preserve the separate shortcut explicitly used to change monitors.
    if mode == "lastmonitor" then
        local name = monitor.name == "HDMI-A-1" and "eDP-1" or "HDMI-A-1"
        if hl.get_monitor(name) then
            hl.dispatch(hl.dsp.focus({monitor = name}))
            hl.dispatch(hl.dsp.cursor.move_to_corner({corner = 2}))
        end
        return
    end
    local active = hl.get_active_window()
    local workspace = hl.get_active_special_workspace(monitor.name) or hl.get_active_workspace(monitor.name)
    local target = actions.choose(hl.get_windows({monitor = monitor.name, mapped = true}), active, monitor, workspace,
        mode == "lastwindowsameworkspace")
    if not target then return end
    local selector = "address:" .. target.address
    local pid, stable_id = target.pid, target.stable_id
    local source = target.workspace.name
    local function valid(window)
        return usable(window, monitor) and window.pid == pid and window.stable_id == stable_id
            and window.workspace.name == source
    end
    -- A stale identity or monitor change must never target another window.
    local current_monitor = hl.get_active_monitor()
    local window = hl.get_window(selector)
    if not current_monitor or current_monitor.id ~= monitor.id or not valid(window) then return end
    local special = hl.get_active_special_workspace(monitor.name)
    if special and special.name ~= source then
        hl.dispatch(hl.dsp.workspace.toggle_special(special.name:sub(9)))
    end
    if source:sub(1, 8) == "special:" and (not special or special.name ~= source) then
        hl.dispatch(hl.dsp.workspace.toggle_special(source:sub(9)))
    end
    if not valid(hl.get_window(selector)) then return end
    hl.dispatch(hl.dsp.focus({window = selector}))
    local focused = hl.get_active_window()
    if valid(focused) and focused.address == target.address and focused.floating then
        hl.dispatch(hl.dsp.window.alter_zorder({window = selector, mode = "top"}))
    end
end

return actions
