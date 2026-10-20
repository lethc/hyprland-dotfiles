-- Shared opening geometry, Super+F and Super+Ctrl+C recovery shortcut.
local geometry = { ratio = 0.8 }
local placement = require("config.window_placement")
local gap, margin = 12, 8
local hyprbar_rules = {}
local pending = {}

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
                or not current.floating or current.fullscreen ~= 0 then return end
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

function geometry.on_open(window)
    if not live(window) then return end
    local monitor, workspace = window.monitor, window.workspace
    local area = geometry.area(monitor)
    -- Refresh the title-bar rules after floating before measuring its frame.
    prepare(window)
    local windows, obstacles, pinned = {}, {}, {}
    for _, other in ipairs(hl.get_windows({mapped=true})) do
        if other.monitor and other.monitor.id == monitor.id and other.workspace
            and not other.hidden and other.accepts_input ~= false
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
    local rect=placement.find(area,obstacles,desired_width,desired_height,
        math.min(420,math.floor(area.width*0.45)),math.min(260,math.floor(area.height*0.45)),gap)
    if rect then place(window,rect);return end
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

return geometry
