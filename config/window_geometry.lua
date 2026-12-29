-- Shared opening geometry, Super+F and Super+Ctrl+C recovery shortcut.
local geometry = { ratio = 0.8 }
local placement = require("config.window_placement")
local widget_space = require("config.widget_space")
local gap, margin = 12, 8
local hyprbar_rules = {}
local pending = {}
local opening_roles, solitary_checks = {}, {}
local opening_sequence = 0
local maximized_frames = {}
local snap_flush = false
local snap_cells = {}
-- The width of the area each window was last placed in.
local placed_width = {}
local flush_tag = "geometry-snap-flush"
-- Edge-to-edge cells lose their border; square corners are a second tag, only when Settings asks
-- for them (snap_corners below).
local square_tag = "geometry-snap-square"
local snap_corners = "rounded"
function geometry.install_snap_rule()
    -- TagMatchEngine compares literal names; unlike class/title, this is not RE2.
    hl.window_rule({name="quickshell-snap-flush",match={tag=flush_tag,float=true},border_size=0})
    hl.window_rule({name="quickshell-snap-square",match={tag=square_tag,float=true},rounding=0})
end
local cell_prefix = "geometry-snap-cell-"
-- The zone a Snap cell tag names, or nil for any other tag.
local function tag_zone(tag)
    local value=tag:sub(1,#cell_prefix)==cell_prefix and tag:sub(#cell_prefix+1) or ""
    local x,y,width,height=value:match("^([%d.]+)_([%d.]+)_([%d.]+)_([%d.]+)%*?$")
    if x then return {tonumber(x),tonumber(y),tonumber(width),tonumber(height)} end
end
local function cell_tag(window, zone)
    for _,tag in ipairs(window.tags or {}) do
        tag=tag:gsub("%*$","")
        if tag:sub(1,#cell_prefix)==cell_prefix then
            hl.dispatch(hl.dsp.window.tag({window="address:"..window.address,tag="-"..tag}))
        end
    end
    if zone then
        local marker=cell_prefix..string.format("%.17f_%.17f_%.17f_%.17f",table.unpack(zone))
        hl.dispatch(hl.dsp.window.tag({window="address:"..window.address,tag="+"..marker}))
    end
end
-- Edge-to-edge cells have no border. Whole or partial, all of them have the same corners: rounded
-- unless Settings asks for square ones.
local function flush_style(window, enabled)
    local selector = "address:"..window.address
    local square = enabled and snap_corners == "square"
    hl.dispatch(hl.dsp.window.tag({window=selector,tag=(enabled and "+" or "-")..flush_tag}))
    hl.dispatch(hl.dsp.window.tag({window=selector,tag=(square and "+" or "-")..square_tag}))
    hl.exec_scheduled_prop_refresh_immediately()
end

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

-- Coordinates describe the complete usable frame, including external title bars. With a `workspace`
-- whose layout is "beside", without the columns of the desktop widgets (see widget_space.lua).
function geometry.area(monitor, flush, workspace)
    local width, height = monitor.width / monitor.scale, monitor.height / monitor.scale
    if monitor.transform % 2 == 1 then width, height = height, width end
    local reserved = monitor.reserved
    local border = math.max(0, hl.get_config("general:border_size") or 1)
    local inset = flush and 0 or margin + border
    local left, right = 0, 0
    if workspace then left, right = widget_space.insets(monitor, workspace) end
    -- Next to a widget there is always a margin, even for edge-to-edge cells.
    local left_inset = left > 0 and left + margin + border or inset
    local right_inset = right > 0 and right + margin + border or inset
    return {
        x = monitor.x + reserved.left + left_inset,
        y = monitor.y + reserved.top + inset,
        width = math.max(1, math.floor(width - reserved.left - reserved.right - left_inset - right_inset)),
        height = math.max(1, math.floor(height - reserved.top - reserved.bottom - 2*inset)),
        monitor_width = width - left - right, monitor_height = height,
    }
end
-- The area of a window's workspace. A pinned one is on all of them: the whole monitor.
function geometry.window_area(window, flush)
    return geometry.area(window.monitor, flush, not window.pinned and window.workspace or nil)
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

local function place(window, rect, settle, arranged, snapped)
    if not live(window) then return end
    if not snapped then
        snap_cells[window.address] = nil
        cell_tag(window,nil)
        flush_style(window,false)
    end
    prepare(window)
    local selector = "address:" .. window.address
    local bar = geometry.hyprbar_height(window)
    local area = geometry.window_area(window, snapped and snap_flush)
    placed_width[window.address] = {stable_id=window.stable_id,width=area.monitor_width}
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
    if geometry.on_placed then geometry.on_placed(window,arranged) end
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
            local bounds = geometry.window_area(current, snapped and snap_flush)
            local titlebar = geometry.hyprbar_height(current)
            if current.size.x > width or current.size.y > height
                or current.at.x < bounds.x or current.at.y-titlebar < bounds.y
                or current.at.x+current.size.x > bounds.x+bounds.width
                or current.at.y+current.size.y > bounds.y+bounds.height then
                place(current,rect,false,arranged,snapped)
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
    local area = geometry.window_area(window)
    local width = math.min(math.floor(area.monitor_width*geometry.ratio),area.width)
    local height = math.min(math.floor(area.monitor_height*geometry.ratio),area.height)
    place(window,{x=area.x+math.floor((area.width-width)/2),y=area.y+math.floor((area.height-height)/2),width=width,height=height},nil,false)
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
    local area = geometry.window_area(window)
    local requested = frame(window)
    local width = math.max(1,math.min(requested.width,math.floor(area.width*geometry.ratio)))
    local height = math.max(1,math.min(requested.height,math.floor(area.height*geometry.ratio)))
    local owner = live(parent) and frame(parent) or area
    place(window,{x=owner.x+math.floor((owner.width-width)/2),y=owner.y+math.floor((owner.height-height)/2),width=width,height=height})
    hl.dispatch(hl.dsp.window.alter_zorder({window="address:"..window.address,mode="top"}))
end

-- Explicit native choices disable floating auto-placement for this workspace.
function geometry.uses_native_layout(workspace)
    local mode = require("config.window_actions").workspace_layout(workspace)
    return mode ~= "auto" and mode ~= "beside"
end
function geometry.can_manage(window, include_hidden)
    return live(window) and (include_hidden or (not window.hidden and window.accepts_input ~= false)) and not window.pinned
        and not geometry.has_explicit_placement(window) and not geometry.is_fullscreen(window)
        and not geometry.auxiliary(window)
end
-- Only the newcomer is resized and moved. Existing frames are read-only,
-- including free windows dragged out of Snap Layouts.
function geometry.cascade(window)
    if not live(window) then return end
    local obstacles,candidates={},{}
    for _,other in ipairs(hl.get_windows({mapped=true})) do
        if live(other) and other.address~=window.address and other.monitor.id==window.monitor.id
            and not other.hidden and other.accepts_input~=false
            and (other.workspace.name==window.workspace.name or other.pinned)
            and not geometry.auxiliary(other) and not geometry.has_explicit_placement(other)
            and not geometry.is_fullscreen(other) then
            obstacles[#obstacles+1]=frame(other)
            if not other.pinned then candidates[#candidates+1]=other end
        end
    end
    table.sort(candidates,function(a,b)
        local ar,br=opening_roles[a.address],opening_roles[b.address]
        local ao,bo=ar and ar.sequence or 0,br and br.sequence or 0
        if ao~=bo then return ao>bo end
        local af,bf=a.focus_history_id or math.huge,b.focus_history_id or math.huge
        if af<0 then af=math.huge end
        if bf<0 then bf=math.huge end
        if af~=bf then return af<bf end
        return a.address<b.address
    end)
    local anchor=candidates[1]
    local last=hl.get_last_window and hl.get_last_window()
    for _,other in ipairs(candidates) do
        if last and other.address==last.address then anchor=other;break end
    end
    local area=geometry.window_area(window)
    local rect=placement.cascade(area,obstacles,area.monitor_width*geometry.ratio,
        area.monitor_height*geometry.ratio,anchor and frame(anchor))
    place(window,rect,nil,false)
end

function geometry.arrange_workspace(workspace)
    if not workspace or not workspace.monitor then return end
    local windows={}
    for _,w in ipairs(hl.get_windows({mapped=true})) do
        if live(w) and w.monitor.id==workspace.monitor.id and w.workspace.name==workspace.name
            and geometry.can_manage(w) and not geometry.is_detached(w) then windows[#windows+1]=w end
    end
    table.sort(windows,function(a,b) return a.address<b.address end)
    -- Returning from a native layout is an explicit workspace action. Its
    -- floating mode uses the same proportional cascade as future openings.
    for _,w in ipairs(windows) do geometry.cascade(w) end
end

local function remember_opening_role(window, auxiliary)
    opening_sequence=opening_sequence+1
    opening_roles[window.address] = {pid=window.pid,stable_id=window.stable_id,sequence=opening_sequence,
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
    if window then snap_cells[window.address]=nil;placed_width[window.address]=nil end
    if not window then return end
    maximized_frames[window.stable_id] = nil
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
        if not geometry.is_arranged(survivor) or not survivor.floating or not original or original.pid ~= survivor.pid or original.stable_id ~= survivor.stable_id
            or math.abs(survivor.at.x-original.x)>2 or math.abs(survivor.at.y-original.y)>2
            or math.abs(survivor.size.x-original.width)>2 or math.abs(survivor.size.y-original.height)>2 then return end
        -- Identical to Snap Layout's complete zone, without raising the parent
        -- above any remaining dialogs or activating an unfocused workspace.
        geometry.snap(survivor,survivor.monitor,0,0,1,1,false)
    end,{timeout=120,type="oneshot"})
end

function geometry.on_open(window)
    if not live(window) then return end
    local auxiliary, parent = geometry.auxiliary(window)
    remember_opening_role(window,auxiliary)
    -- i3 style: a launched app takes the next free workspace (see launch_workspace).
    if not window.pinned and require("config.launch_workspace").claim(window, auxiliary) then
        window = hl.get_window("address:"..window.address) or window
        if not live(window) then return end
    end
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
    if window.pinned then
        -- Keep small pinned utilities at their requested position, but on screen.
        local rect=frame(window)
        place(window,rect,nil,false)
        return
    end
    geometry.cascade(window)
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
function geometry.snap(window, monitor, x, y, width, height, raise)
    if not live(window) or not monitor or window.monitor.id ~= monitor.id then return end
    if geometry.on_snap then geometry.on_snap(window) end
    snap_cells[window.address] = {pid=window.pid,stable_id=window.stable_id,monitor=monitor.id,workspace=window.workspace.name,zone={x,y,width,height}}
    cell_tag(window,{x,y,width,height})
    flush_style(window,snap_flush)
    local area = geometry.window_area(window,snap_flush)
    local gap = snap_flush and 0 or gap
    local left = x > 0 and gap/2 or 0
    local top = y > 0 and gap/2 or 0
    local right = x+width < 0.999 and gap/2 or 0
    local bottom = y+height < 0.999 and gap/2 or 0
    place(window, {
        x=area.x+math.floor(area.width*x+left),
        y=area.y+math.floor(area.height*y+top),
        width=math.floor(area.width*width-left-right),
        height=math.floor(area.height*height-top-bottom),
    },true,true,true)
    if raise ~= false then hl.dispatch(hl.dsp.window.alter_zorder({window="address:"..window.address,mode="top"})) end
end

-- A native layout released to free floating must not retain an obsolete Snap cell.
function geometry.release_snap(window)
    snap_cells[window.address] = nil
    cell_tag(window,nil)
    flush_style(window,false)
end

function geometry.snap_flush_enabled() return snap_flush end

function geometry.snap_corners() return snap_corners end

-- Whether a window still holds the Snap cell this record names.
local function holds_cell(w, record)
    return live(w) and w.pid==record.pid and w.stable_id==record.stable_id
        and w.monitor.id==record.monitor and w.workspace.name==record.workspace and w.floating
end

-- enabled: edge-to-edge cells. corners ("rounded" or "square", optional): the corners of those cells.
function geometry.set_snap_flush(enabled, corners)
    assert(type(enabled)=="boolean")
    assert(corners==nil or corners=="rounded" or corners=="square")
    -- Window-owned zone tags survive a configuration/Quickshell reload without
    -- claiming ordinary floating windows or guessing from their geometry.
    local recovered=false
    for _,w in ipairs(hl.get_windows({mapped=true})) do
        if live(w) and not snap_cells[w.address] then
            for _,tag in ipairs(w.tags or {}) do
                local zone=tag_zone(tag)
                if zone then
                    snap_cells[w.address]={pid=w.pid,stable_id=w.stable_id,monitor=w.monitor.id,workspace=w.workspace.name,zone=zone}
                    recovered=true
                end
            end
        end
    end
    local corners_changed = corners ~= nil and corners ~= snap_corners
    if corners then snap_corners = corners end
    if snap_flush==enabled and not recovered then
        -- Only the corners changed: no window has to move.
        if corners_changed and snap_flush then
            for address,record in pairs(snap_cells) do
                local w=hl.get_window("address:"..address)
                if holds_cell(w,record) then flush_style(w,true) end
            end
        end
        return
    end
    snap_flush=enabled
    local records={}
    for address,record in pairs(snap_cells) do records[address]=record end
    for address,record in pairs(records) do
        local w=hl.get_window("address:"..address)
        if holds_cell(w,record) then
            local flush=false
            for _,tag in ipairs(w.tags or {}) do if tag:gsub("%*$","")==flush_tag then flush=true end end
            -- After a reload the cells are already in place, and the bar may not have reserved its
            -- edge yet: placing them again would put them under it.
            if flush==enabled then flush_style(w,enabled)
            else geometry.snap(w,w.monitor,record.zone[1],record.zone[2],record.zone[3],record.zone[4],false) end
        else snap_cells[address]=nil end
    end
end

-- Native title-bar maximise uses the same floating full zone as a top drop.
-- Client-only maximised state updates CSD restore icons without native tiling.
function geometry.maximize(window, requested)
    if not live(window) or geometry.is_fullscreen(window) then return end
    local area, rect = geometry.window_area(window,snap_flush), frame(window)
    local complete = window.floating and math.abs(rect.x-area.x)<=2 and math.abs(rect.y-area.y)<=2
        and math.abs(rect.width-area.width)<=2 and math.abs(rect.height-area.height)<=2
    local saved = maximized_frames[window.stable_id]
    local restore = requested == false or (requested == nil and complete)
        or (requested == true and complete and (tonumber(window.fullscreen_client) or 0) == 0)
    if restore then
        maximized_frames[window.stable_id] = nil
        if not complete then
            hl.dispatch(hl.dsp.window.fullscreen_state({window="address:"..window.address,internal=0,client=0}))
            return
        end
        if not saved or saved.pid~=window.pid or saved.monitor~=window.monitor.id
            or saved.workspace~=window.workspace.name then
            local width=math.min(area.width,math.floor(area.monitor_width*geometry.ratio))
            local height=math.min(area.height,math.floor(area.monitor_height*geometry.ratio))
            saved={rect={x=area.x+math.floor((area.width-width)/2),y=area.y+math.floor((area.height-height)/2),width=width,height=height}}
        end
        if geometry.on_snap then geometry.on_snap(window) end
        place(window,saved.rect,true,false)
    else
        if not complete then
            maximized_frames[window.stable_id]={pid=window.pid,monitor=window.monitor.id,workspace=window.workspace.name,rect=rect,
                x=window.monitor.x,y=window.monitor.y}
            geometry.snap(window,window.monitor,0,0,1,1)
        end
        hl.dispatch(hl.dsp.window.fullscreen_state({window="address:"..window.address,internal=0,client=1}))
    end
    hl.dispatch(hl.dsp.window.alter_zorder({window="address:"..window.address,mode="top"}))
end

-- Dock moves can rebase floating coordinates onto the parking workspace.
-- Restore the saved client rectangle relative to the destination monitor,
-- clamping only when its usable bounds changed (unplug, scale or reserved bar).
function geometry.restore_dock(window,x,y,width,height,origin_x,origin_y,floating,free)
    if not live(window) then return end
    geometry.cancel_pending(window)
    if not floating then
        hl.dispatch(hl.dsp.window.float({window="address:"..window.address,action="disable"}))
        return
    end
    if geometry.on_snap then geometry.on_snap(window) end
    local bar=geometry.hyprbar_height(window)
    local arranged
    if free then arranged=false end
    local snapped,zone=false
    if not free then
        for _,tag in ipairs(window.tags or {}) do
            if tag:sub(1,#cell_prefix)==cell_prefix then snapped=true;zone=tag_zone(tag) or zone end
        end
    end
    if snapped then flush_style(window,snap_flush) end
    place(window,{x=window.monitor.x+x-origin_x,y=window.monitor.y+y-origin_y-bar,width=width,height=height+bar},false,arranged,snapped)
end

-- The frame of a window, from the corner of its monitor when `relative`.
function geometry.window_frame(window, relative)
    local rect = frame(window)
    if relative then rect.x=rect.x-window.monitor.x;rect.y=rect.y-window.monitor.y end
    return rect
end
local function near(a, b)
    return math.abs(a.x-b.x)<=2 and math.abs(a.y-b.y)<=2
        and math.abs(a.width-b.width)<=2 and math.abs(a.height-b.height)<=2
end
function geometry.same_frame(window, rect) return near(frame(window),rect) end

-- The same place and share of the screen on another monitor. Dialogs and windows whose size a rule
-- chose (`fixed`) keep it while there is room.
local least = {width=420,height=260}
local function translate(rect, from, to, fixed)
    local sx,sy=to.width/from.width,to.height/from.height
    local width,height=rect.width*sx,rect.height*sy
    if fixed then
        width=math.min(rect.width,to.width*geometry.ratio)
        height=math.min(rect.height,to.height*geometry.ratio)
    else
        -- Never so small that it is of no use, unless it already was.
        width=math.max(width,math.min(rect.width,least.width))
        height=math.max(height,math.min(rect.height,least.height))
    end
    local x=to.x+(rect.x+rect.width/2-from.x)*sx-width/2
    local y=to.y+(rect.y+rect.height/2-from.y)*sy-height/2
    return {x=math.floor(x+.5),y=math.floor(y+.5),width=math.floor(width+.5),height=math.floor(height+.5)}
end

-- Fit a floating window that came along with its workspace from the monitor `move.from`, which may be
-- gone. Hyprland left it at the same distance from the corner, with the same size in pixels. `memory`
-- keeps its frame on each monitor: going back unchanged returns it exactly to where it was.
function geometry.refit(window, move, memory)
    if not live(window) or not window.floating or geometry.is_fullscreen(window) then return end
    local monitor,from=window.monitor,move.from
    move.rect=move.rect or geometry.window_frame(window,true)
    local source,target=geometry.area(from,false,not window.pinned and window.workspace or nil),geometry.window_area(window)
    local maximized=maximized_frames[window.stable_id]
    if maximized and maximized.pid==window.pid then
        -- Where it goes when it stops being maximised.
        move.maximized=move.maximized or {x=maximized.rect.x-maximized.x,y=maximized.rect.y-maximized.y,
            width=maximized.rect.width,height=maximized.rect.height}
        maximized.rect=translate(move.maximized,source,target)
        maximized.monitor,maximized.x,maximized.y=monitor.id,monitor.x,monitor.y
        maximized.workspace=window.workspace.name
    end
    local zone
    for _,tag in ipairs(window.tags or {}) do zone=tag_zone(tag) or zone end
    if zone then
        local client=tonumber(window.fullscreen_client) or 0
        geometry.snap(window,monitor,zone[1],zone[2],zone[3],zone[4],false)
        -- place() clears it; it is what makes a title bar offer "restore".
        if client==1 then hl.dispatch(hl.dsp.window.fullscreen_state({window="address:"..window.address,internal=0,client=1})) end
        return
    end
    local screen=function(m) return ("%s %s %s %s"):format(m.width,m.height,m.scale,m.transform) end
    memory.frames=memory.frames or {}
    local back,last=memory.frames[monitor.name],memory.last
    if back and back.screen==screen(monitor) and last and last.monitor==from.name and near(last.rect,move.rect) then
        move.back={monitor=monitor.name,rect=back.rect}
    end
    local rect
    if move.back and move.back.monitor==monitor.name then
        local r=move.back.rect
        rect={x=r.x+monitor.x,y=r.y+monitor.y,width=r.width,height=r.height}
    end
    memory.frames[from.name]={rect=move.rect,screen=screen(from)}
    local auxiliary=geometry.auxiliary(window)
    local fixed=auxiliary or window.pinned or geometry.has_explicit_placement(window)
    rect=rect or translate(move.rect,source,target,fixed)
    local arranged=false
    if auxiliary or window.pinned or geometry.is_arranged(window) then arranged=nil end
    place(window,rect,true,arranged)
end

local function inside(rect, area)
    return rect.x>=area.x-2 and rect.y>=area.y-2 and rect.x+rect.width<=area.x+area.width+2
        and rect.y+rect.height<=area.y+area.height+2
end

-- Whether its workspace leaves it more or less room than where it was placed.
function geometry.outgrown(window)
    if not live(window) then return false end
    local record = placed_width[window.address]
    local area = geometry.window_area(window)
    local before = record and record.stable_id == window.stable_id and record.width or geometry.area(window.monitor).monitor_width
    return before ~= area.monitor_width
end

-- Fit a floating window after the area of its workspace changed from `before`, if known: Snap cells
-- are resolved again, windows arranged side by side keep their share and free ones only move, or
-- shrink, when they would cover a widget, or any edge of the area with `strict`.
function geometry.fit_area(window, before, strict)
    if not live(window) or not window.floating or window.pinned or geometry.is_fullscreen(window)
        or geometry.has_explicit_placement(window) then return end
    local zone
    for _,tag in ipairs(window.tags or {}) do zone=tag_zone(tag) or zone end
    if zone then
        local client=tonumber(window.fullscreen_client) or 0
        geometry.snap(window,window.monitor,zone[1],zone[2],zone[3],zone[4],false)
        if client==1 then hl.dispatch(hl.dsp.window.fullscreen_state({window="address:"..window.address,internal=0,client=1})) end
        return
    end
    local area,rect=geometry.window_area(window),frame(window)
    local arranged=geometry.is_arranged(window)
    if arranged and before then
        place(window,translate(rect,before,area),true)
    elseif (strict or geometry.beside_widget(window)) and not inside(rect,area) then
        local kept=nil
        if not arranged and not geometry.auxiliary(window) then kept=false end
        place(window,rect,true,kept)
    end
end

-- Put a window sent to another workspace where it was before it was dragged: `origin` is what
-- drag_origin gave. Without it, or from another monitor, it only has to be inside.
function geometry.deliver(window, origin)
    if not live(window) then return end
    local here=origin and origin.monitor==window.monitor.id
    if here and origin.zone then
        local zone=origin.zone
        geometry.snap(window,window.monitor,zone[1],zone[2],zone[3],zone[4],false)
    else
        place(window,here and origin.rect or frame(window),true,false)
    end
end

-- Whether a widget takes part of the monitor from this window.
function geometry.beside_widget(window)
    local left,right=0,0
    if not window.pinned then left,right=widget_space.insets(window.monitor,window.workspace) end
    return left+right>0
end

-- The whole area, without covering the widgets: Hyprland's own maximised state would.
function geometry.toggle_maximized(window)
    if live(window) and window.floating and geometry.beside_widget(window) and window.fullscreen==0 then
        geometry.maximize(window)
    else
        hl.dispatch(hl.dsp.window.fullscreen({mode="maximized",action="toggle"}))
    end
end

function geometry.cancel_pending(window)
    pending["address:"..window.address] = nil
end
require("config.window_drag_geometry").attach(geometry,{live=live,frame=frame,place=place,zone=tag_zone})
return geometry
