-- Shared opening geometry, Super+F and Super+Ctrl+C recovery shortcut.
local geometry = { ratio = 0.8 }
local placement = require("config.window_placement")
local gap, margin = 12, 8
local hyprbar_rules = {}
local pending = {}
local opening_roles, solitary_checks = {}, {}

-- Explicit geometry in window_rule.lua wins over automatic placement. Mirror
-- matching through native dynamic tags: Hyprland remains responsible for RE2,
-- compound conditions and changing titles. Do not overwrite the user's own tag.
local explicit_rules = {}
local placement_effects = {
    "float", "tile", "fullscreen", "maximize", "fullscreen_state", "center",
    "move", "size", "monitor", "workspace", "pin", "group", "pseudo",
    "scrolling_width", "min_size", "max_size", "persistent_size",
    "keep_aspect_ratio", "no_max_size",
}
function geometry.window_rule(spec)
    local result = hl.window_rule(spec)
    for _, effect in ipairs(placement_effects) do
        if spec[effect] ~= nil then
            local marker = "geometry-explicit-" .. (#explicit_rules + 1)
            explicit_rules[#explicit_rules + 1] = marker
            hl.window_rule({name=marker,match=spec.match,enabled=spec.enabled,tag=marker})
            break
        end
    end
    return result
end

function geometry.has_explicit_placement(window)
    local tags = {}
    for _, tag in ipairs(window.tags or {}) do tags[tag:gsub("%*$", "")] = true end
    for _, marker in ipairs(explicit_rules) do
        if tags[marker] then return true end
    end
    return false
end

-- Mirror the result of each real Hyprbars visibility rule in a unique dynamic
-- tag. This keeps RE2 matching and rule precedence in Hyprland itself.
function geometry.hyprbar_rule(spec)
	local marker = "geometry-hyprbar-" .. (#hyprbar_rules + 1)
	hyprbar_rules[#hyprbar_rules + 1] = {
		marker = marker,
		hidden = spec["hyprbars:no_bar"],
	}
	spec.tag = marker
	return hl.window_rule(spec)
end

function geometry.hyprbar_height(window)
	if not hl.plugin or not hl.plugin.hyprbars or not hl.get_config("plugin:hyprbars:enabled") then
		return 0
	end
	local matched = {}
	for _, tag in ipairs(window.tags) do
		matched[tag:gsub("%*$", "")] = true
	end
	local hidden = false
	for _, rule in ipairs(hyprbar_rules) do
		if matched[rule.marker] then
			hidden = rule.hidden
		end
	end
	return hidden and 0 or math.max(0, hl.get_config("plugin:hyprbars:bar_height") or 0)
end

-- Coordinates describe the complete usable frame, including external title bars.
function geometry.area(monitor)
    local width, height = monitor.width / monitor.scale, monitor.height / monitor.scale
    if monitor.transform % 2 == 1 then width, height = height, width end
    local reserved = monitor.reserved
    local border = math.max(0, hl.get_config("general:border_size") or 1)
    local inset = margin + border
    return {
        x = monitor.x + reserved.left + inset,
        y = monitor.y + reserved.top + inset,
        width = math.max(1, math.floor(width - reserved.left - reserved.right - 2*inset)),
        height = math.max(1, math.floor(height - reserved.top - reserved.bottom - 2*inset)),
        monitor_width = width, monitor_height = height,
    }
end

local function live(window)
    if not window or not window.mapped or not window.monitor or not window.workspace then return false end
    if window.workspace.name == "special:quickshell-dock" then return false end
    local current = hl.get_window("address:" .. window.address)
    return current and current.pid == window.pid and current.stable_id == window.stable_id
end

local function prepare(window)
    local selector = "address:" .. window.address
    hl.dispatch(hl.dsp.window.fullscreen_state({window=selector,internal=0,client=0}))
    hl.dispatch(hl.dsp.window.float({window=selector,action="enable"}))
    hl.exec_scheduled_prop_refresh_immediately()
end

local function place(window, rect, settle)
    if not live(window) then return end
    prepare(window)
    local selector = "address:" .. window.address
    local bar = geometry.hyprbar_height(window)
    local area = geometry.area(window.monitor)
    local width = math.max(1,math.floor(math.min(rect.width,area.width)))
    local height = math.max(1,math.floor(math.min(rect.height,area.height)-bar))
    hl.dispatch(hl.dsp.window.resize({window=selector,x=width,y=height}))
    -- Some clients advertise a minimum larger than the entire monitor. Relax
    -- that constraint only when it prevents this frame from fitting its slot.
    if window.size.x > width or window.size.y > height then
        hl.dispatch(hl.dsp.window.set_prop({window=selector,prop="min_size",value="1 1"}))
        hl.dispatch(hl.dsp.window.resize({window=selector,x=width,y=height}))
    end
    local size = window.size
    local x = math.max(area.x, math.min(rect.x+math.floor((rect.width-size.x)/2), area.x+area.width-size.x))
    local y = math.max(area.y, math.min(rect.y+math.floor((rect.height-size.y-bar)/2), area.y+area.height-size.y-bar))
    hl.dispatch(hl.dsp.window.move({window=selector,x=math.floor(x),y=math.floor(y+bar),relative=false}))
    if geometry.on_placed then geometry.on_placed(window) end
    if settle ~= false then
        local record = {pid=window.pid,stable_id=window.stable_id,monitor=window.monitor.id,workspace=window.workspace.name}
        pending[selector] = record
        -- GTK and XWayland can publish their first size constraints after map.
        -- Recheck once, guarded against closure, moves and a newer placement.
        record.timer = hl.timer(function()
            if pending[selector] ~= record then return end
            pending[selector] = nil
            local current = hl.get_window(selector)
            if not live(current) or current.pid ~= record.pid or current.stable_id ~= record.stable_id
                or current.monitor.id ~= record.monitor or current.workspace.name ~= record.workspace
                or not current.floating or current.fullscreen ~= 0 or geometry.uses_native_layout(current.workspace) then return end
            local bounds = geometry.area(current.monitor)
            local titlebar = geometry.hyprbar_height(current)
            if current.size.x > width or current.size.y > height
                or current.at.x < bounds.x or current.at.y-titlebar < bounds.y
                or current.at.x+current.size.x > bounds.x+bounds.width
                or current.at.y+current.size.y > bounds.y+bounds.height then
                place(current,rect,false)
            end
        end,{timeout=180,type="oneshot"})
    end
end

local function frame(window)
    local bar = geometry.hyprbar_height(window)
    return {x=window.at.x,y=window.at.y-bar,width=window.size.x,height=window.size.y+bar}
end

function geometry.center(window)
    if not live(window) then return end
    local area = geometry.area(window.monitor)
    local width = math.min(math.floor(area.monitor_width*geometry.ratio),area.width)
    local height = math.min(math.floor(area.monitor_height*geometry.ratio),area.height)
    place(window,{x=area.x+math.floor((area.width-width)/2),y=area.y+math.floor((area.height-height)/2),width=width,height=height})
end

-- At window.open the newly mapped window is already counted. Static w[1]
-- rules can also match a second window during the earlier mapping passes.
function geometry.is_first(window)
	if not window or not window.mapped then
		return false
	end
	local workspace = window.workspace
	return workspace ~= nil and workspace.windows == 1 and workspace.name ~= "special:quickshell-dock"
end

-- Auxiliary windows are independent overlays, never participants in reflow.
local viewer_classes = {
    ["org.gnome.loupe"]=true,["org.gnome.eog"]=true,["eog"]=true,
    ["org.kde.gwenview"]=true,["gwenview"]=true,["imv"]=true,["feh"]=true,
    ["mpv"]=true,["vlc"]=true,["org.videolan.vlc"]=true,
    ["io.github.celluloid_player.celluloid"]=true,["org.gnome.totem"]=true,
    ["org.kde.haruna"]=true,["org.kde.dragonplayer"]=true,
}
function geometry.is_fullscreen(window)
    return (tonumber(window.fullscreen) or 0) >= 2 or (tonumber(window.fullscreen_client) or 0) >= 2
end

-- Telegram uses the same application ID for its main window and media overlay.
-- Match the overlay title as well, including per-account Wayland app-ID suffixes.
function geometry.is_telegram_media(window)
    local class = (window.class or ""):lower()
    local telegram = class == "org.telegram.desktop" or class:match("^org%.telegram%.desktop%.")
        or class == "telegramdesktop" or class == "telegram-desktop" or class == "64gram"
        or class == "io.github.tdesktop_x64.tdesktop"
    if not telegram then return false end
    local title = (window.title or ""):lower()
    local initial = (window.initial_title or ""):lower()
    return title == "media viewer" or initial == "media viewer"
        or title == "visor multimedia" or initial == "visor multimedia"
end

-- Portal dialogs run in a separate process and may lack a protocol parent.
-- Match their application identity, not translated titles such as Open/Save.
function geometry.is_portal(window)
    for _, id in ipairs({window.class or "",window.initial_class or ""}) do
        local class = id:lower()
        if class:match("^org%.freedesktop%.impl%.portal%.desktop%.")
            or class:match("^xdg%-desktop%-portal%-") or class == "org.freedesktop.portal.desktop"
            or class == "kdialog" or class == "org.kde.kdialog" or class == "zenity" then return true end
    end
    return false
end

local function portal_owner(window)
    local function eligible(candidate)
        return live(candidate) and candidate.address ~= window.address and not candidate.hidden
            and candidate.monitor.id == window.monitor.id and candidate.workspace.name == window.workspace.name
            and not geometry.is_portal(candidate)
    end
    local active = hl.get_active_window and hl.get_active_window()
    if eligible(active) then return active end
    local last = hl.get_last_window and hl.get_last_window()
    if eligible(last) then return last end
    local owner, best = nil, math.huge
    for _, candidate in ipairs(hl.get_windows({mapped=true})) do
        if eligible(candidate) then
            local history = candidate.focus_history_id
            if history and history >= 0 and history < best then owner=candidate;best=history end
        end
    end
    return owner
end

function geometry.auxiliary(window)
    if not live(window) then return false end
    local parent, modal
    local bridge = hl.plugin and hl.plugin.quickshell_snap
    if bridge and bridge.window_role then
        local address
        address, modal = bridge.window_role(window.address,window.pid,window.stable_id)
        if address then
            local candidate = hl.get_window("address:"..address)
            if live(candidate) and candidate.monitor.id == window.monitor.id
                and candidate.workspace.name == window.workspace.name then parent=candidate end
        end
    end
    local tagged = false
    for _, tag in ipairs(window.tags or {}) do
        if tag:gsub("%*$", "") == "geometry-auxiliary" then tagged=true end
    end
    local title = (window.initial_title or window.title or ""):lower()
    local dialog_title = title:match("^propiedades de ") or title:match("^properties for ")
        or title:match("^properties of ") or title == "properties" or title == "propiedades"
    local portal = geometry.is_portal(window)
    local auxiliary = parent ~= nil or modal or tagged or dialog_title or portal or geometry.is_telegram_media(window) or viewer_classes[(window.class or ""):lower()]
    if portal and not parent then parent=portal_owner(window) end
    if auxiliary and not parent and (modal or dialog_title or tagged) then
        for _, candidate in ipairs(hl.get_windows({mapped=true})) do
            if candidate.address ~= window.address and candidate.pid == window.pid
                and live(candidate) and not candidate.hidden and candidate.monitor.id == window.monitor.id
                and candidate.workspace.name == window.workspace.name then
                if not parent or candidate.size.x*candidate.size.y > parent.size.x*parent.size.y then parent=candidate end
            end
        end
    end
    return not not auxiliary, parent
end

function geometry.place_auxiliary(window, parent)
    if not live(window) or geometry.is_fullscreen(window) then return end
    local area = geometry.area(window.monitor)
    local requested = frame(window)
    local width = math.max(1,math.min(requested.width,math.floor(area.width*geometry.ratio)))
    local height = math.max(1,math.min(requested.height,math.floor(area.height*geometry.ratio)))
    local owner = live(parent) and frame(parent) or area
    place(window,{x=owner.x+math.floor((owner.width-width)/2),y=owner.y+math.floor((owner.height-height)/2),width=width,height=height})
    hl.dispatch(hl.dsp.window.alter_zorder({window="address:"..window.address,mode="top"}))
end

-- Explicit native choices disable floating auto-placement for this workspace.
function geometry.uses_native_layout(workspace)
    return require("config.window_actions").workspace_layout(workspace) ~= "auto"
end
function geometry.can_manage(window, include_hidden)
    return live(window) and (include_hidden or (not window.hidden and window.accepts_input ~= false)) and not window.pinned
        and not geometry.has_explicit_placement(window) and not geometry.is_fullscreen(window)
        and not geometry.auxiliary(window)
end
function geometry.arrange_workspace(workspace)
    if not workspace or not workspace.monitor then return end
    local windows,pinned={},{}
    for _,w in ipairs(hl.get_windows({mapped=true})) do
        if live(w) and w.monitor.id==workspace.monitor.id then
            if w.pinned then pinned[#pinned+1]=frame(w)
            elseif w.workspace.name==workspace.name and geometry.can_manage(w) and not geometry.is_detached(w) then
                windows[#windows+1]=w
            end
        end
    end
    if #windows==0 then return end
    table.sort(windows,function(a,b)
        if a.at.y~=b.at.y then return a.at.y<b.at.y end
        if a.at.x~=b.at.x then return a.at.x<b.at.x end
        return a.address<b.address
    end)
    if #windows==1 then geometry.center(windows[1]);return end
    local area=geometry.area(workspace.monitor)
    local free=placement.free(area,pinned,gap)
    if not free[1] then return end
    local cells=placement.grid(free[1],#windows,gap)
    for i,w in ipairs(windows) do place(w,cells[i]) end
end

local function remember_opening_role(window, auxiliary)
    opening_roles[window.address] = {pid=window.pid,stable_id=window.stable_id,
        monitor=window.monitor.id,workspace=window.workspace.name,primary=not auxiliary and not window.pinned and not geometry.has_explicit_placement(window)}
end

-- Reloading the configuration must also cover windows already on the desktop.
function geometry.remember_existing()
    if geometry.seed_drag then geometry.seed_drag() end
    for _, window in ipairs(hl.get_windows({mapped=true})) do
        if live(window) then remember_opening_role(window,geometry.auxiliary(window)) end
    end
end

function geometry.on_close(window)
    if not window then return end
    local address = window.address
    local closed = opening_roles[address]
    local detached = geometry.is_detached and geometry.is_detached(window)
    if geometry.forget_drag then geometry.forget_drag(window) end
    opening_roles[address] = nil
    pending["address:"..address] = nil
    -- Kitty may disconnect before window.close, so its live PID is already -1.
    -- Address + stable ID still identify the recorded window. Reject a different
    -- positive PID, but do not discard a valid close solely for a vanished PID.
    local closing_pid = tonumber(window.pid)
    if not closed or closed.stable_id ~= window.stable_id
        or (closing_pid and closing_pid > 0 and closed.pid ~= closing_pid)
        or not closed.primary or detached or window.pinned or geometry.has_explicit_placement(window) then return end
    local monitor = window.monitor and window.monitor.id or closed.monitor
    local workspace = window.workspace and window.workspace.name or closed.workspace
    if workspace == "special:quickshell-dock" or (window.workspace and geometry.uses_native_layout(window.workspace)) then return end
    local key = tostring(monitor)..":"..workspace
    local check = solitary_checks[key]
    if check then check.closed[address] = closed;return end
    check = {closed={[address]=closed},candidates={}}
    solitary_checks[key] = check
    for _, candidate in ipairs(hl.get_windows({mapped=true})) do
        if live(candidate) and candidate.address ~= address and candidate.monitor.id == monitor
            and candidate.workspace.name == workspace and not candidate.hidden then
            check.candidates[candidate.address] = {pid=candidate.pid,stable_id=candidate.stable_id,
                x=candidate.at.x,y=candidate.at.y,width=candidate.size.x,height=candidate.size.y}
        end
    end
    -- Close is emitted before unmapping finishes. Coalesce rapid closes, then
    -- count only the original monitor/workspace without changing focus or z-order.
    check.timer = hl.timer(function()
        if solitary_checks[key] ~= check then return end
        solitary_checks[key] = nil
        local remaining = {}
        for _, candidate in ipairs(hl.get_windows({mapped=true})) do
            local excluded = check.closed[candidate.address]
            if live(candidate) and candidate.monitor.id == monitor and candidate.workspace.name == workspace
                and not candidate.hidden and candidate.accepts_input ~= false
                and not (excluded and excluded.pid == candidate.pid and excluded.stable_id == candidate.stable_id) then
                if geometry.is_fullscreen(candidate) then return end
                if not candidate.pinned and not geometry.auxiliary(candidate) and not geometry.has_explicit_placement(candidate) and not geometry.is_detached(candidate) then
                    table.insert(remaining,candidate)
                end
            end
        end
        if #remaining ~= 1 then return end
        local survivor = remaining[1]
        local original = check.candidates[survivor.address]
        if not survivor.floating or not original or original.pid ~= survivor.pid or original.stable_id ~= survivor.stable_id
            or math.abs(survivor.at.x-original.x)>2 or math.abs(survivor.at.y-original.y)>2
            or math.abs(survivor.size.x-original.width)>2 or math.abs(survivor.size.y-original.height)>2 then return end
        -- Identical to Snap Layout's complete zone, without raising the parent
        -- above any remaining dialogs or activating an unfocused workspace.
        place(survivor,geometry.area(survivor.monitor))
    end,{timeout=120,type="oneshot"})
end

function geometry.on_open(window)
    if not live(window) then return end
    local auxiliary, parent = geometry.auxiliary(window)
    remember_opening_role(window,auxiliary)
    if geometry.has_explicit_placement(window) then return end
    if geometry.is_fullscreen(window) then return end
    if geometry.is_telegram_media(window) then
        hl.dispatch(hl.dsp.window.fullscreen_state({window="address:"..window.address,internal=2,client=2}))
        hl.exec_scheduled_prop_refresh_immediately()
        return
    end
    if auxiliary then geometry.place_auxiliary(window,parent);return end
    if geometry.uses_native_layout(window.workspace) then
        geometry.cancel_pending(window)
        hl.dispatch(hl.dsp.window.float({window="address:"..window.address,action="disable"}))
        hl.exec_scheduled_prop_refresh_immediately()
        return
    end
    local monitor, workspace = window.monitor, window.workspace
    local area = geometry.area(monitor)
    -- Refresh the title-bar rules after floating before measuring its frame.
    prepare(window)
    local windows, obstacles, pinned = {}, {}, {}
    for _, other in ipairs(hl.get_windows({mapped=true})) do
        if other.monitor and other.monitor.id == monitor.id and other.workspace
            and not other.hidden and other.accepts_input ~= false
            and not geometry.auxiliary(other) and not geometry.has_explicit_placement(other) and not geometry.is_detached(other) and not geometry.is_fullscreen(other)
            and (other.workspace.name == workspace.name or other.pinned) then
            if other.pinned then
                if other.address ~= window.address then table.insert(obstacles,frame(other));table.insert(pinned,frame(other)) end
            else
                table.insert(windows,other)
                if other.address ~= window.address then table.insert(obstacles,frame(other)) end
            end
        end
    end
    if window.pinned then
        -- Keep small pinned utilities at their requested position, but on screen.
        local rect=frame(window);rect.width=math.min(rect.width,area.width);rect.height=math.min(rect.height,area.height)
        place(window,rect)
        return
    end
    if #windows <= 1 and #obstacles == 0 then geometry.center(window);return end
    local desired_width=math.min(math.floor(area.monitor_width*geometry.ratio),area.width)
    local desired_height=math.min(math.floor(area.monitor_height*geometry.ratio),area.height)
    -- Three/four normal windows always adopt their complete layout, even if
    -- a small unused rectangle could fit the newcomer without rearranging.
    if #windows ~= 3 and #windows ~= 4 then
        local rect=placement.find(area,obstacles,desired_width,desired_height,
            math.min(420,math.floor(area.width*0.45)),math.min(260,math.floor(area.height*0.45)),gap)
        if rect then place(window,rect);return end
    end
    -- The previous 80% frame leaves no useful gap for another normal app.
    -- Make room only on this monitor/workspace, preserving spatial order.
    table.sort(windows,function(a,b)
        if a.address == window.address then return false end
        if b.address == window.address then return true end
        if a.at.y ~= b.at.y then return a.at.y < b.at.y end
        if a.at.x ~= b.at.x then return a.at.x < b.at.x end
        return a.address < b.address
    end)
    local free=placement.free(area,pinned,gap)
    local cells=placement.grid(free[1] or area,#windows,gap)
    for i,other in ipairs(windows) do place(other,cells[i]) end
end

-- Keep the new Float shortcut consistent with automatic opening geometry.
-- Use explicit enable/disable, so a deferred property refresh cannot toggle twice.
function geometry.toggle_float(window)
	if not window or not window.mapped or not window.monitor then
		return
	end
	if window.workspace and window.workspace.name == "special:quickshell-dock" then
		return
	end
	if window.floating then
		hl.dispatch(hl.dsp.window.float({ window = "address:" .. window.address, action = "disable" }))
	elseif geometry.is_first(window) then
		geometry.center(window)
	else
		hl.dispatch(hl.dsp.window.float({ window = "address:" .. window.address, action = "enable" }))
	end
end

-- Apply one validated Snap Layout cell after the compositor ends its drag.
function geometry.snap(window, monitor, x, y, width, height)
    if not live(window) or not monitor or window.monitor.id ~= monitor.id then return end
    if geometry.on_snap then geometry.on_snap(window) end
    local area = geometry.area(monitor)
    local left = x > 0 and gap/2 or 0
    local top = y > 0 and gap/2 or 0
    local right = x+width < 0.999 and gap/2 or 0
    local bottom = y+height < 0.999 and gap/2 or 0
    place(window, {
        x=area.x+math.floor(area.width*x+left),
        y=area.y+math.floor(area.height*y+top),
        width=math.floor(area.width*width-left-right),
        height=math.floor(area.height*height-top-bottom),
    })
    hl.dispatch(hl.dsp.window.alter_zorder({window="address:"..window.address,mode="top"}))
end

function geometry.cancel_pending(window)
    pending["address:"..window.address] = nil
end
require("config.window_drag_geometry").attach(geometry,{live=live,frame=frame,place=place})
return geometry
