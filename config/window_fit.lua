-- Fit the floating windows of a workspace that changes monitor, as when the external one is connected
-- or disconnected: Hyprland keeps their size in pixels, which may not even fit the other screen.
-- How each window is fitted is up to window_geometry.refit; this notices the change and waits for the
-- new monitor to be ready.
local geometry = require("config.window_geometry")

local fit = {}
-- The bar of a monitor just connected takes a moment to reserve its place: keep looking for a while.
local first_look, look_every, looks = 120, 250, 14
local parking = "special:quickshell-dock"

local monitors = {} -- name -> its size and reserved edges, still known once it is disconnected
local homes = {} -- workspace -> the monitor it was on
local pins = {} -- pinned window -> its monitor, which it does not leave along with its workspace
local waiting = {} -- window -> { window identity, from = monitor }
local memory = {} -- window -> the frame it had on each monitor
local timer, looked

local function key(window)
	return window.address .. ":" .. tostring(window.stable_id)
end

local function learn()
	for _, monitor in ipairs(hl.get_monitors()) do
		local reserved = monitor.reserved
		monitors[monitor.name] = {
			name = monitor.name, x = 0, y = 0, left = monitor.x, top = monitor.y, width = monitor.width, height = monitor.height,
			scale = monitor.scale, transform = monitor.transform,
			reserved = { left = reserved.left, top = reserved.top, right = reserved.right, bottom = reserved.bottom },
		}
	end
	for _, workspace in ipairs(hl.get_workspaces()) do
		if workspace.monitor then
			homes[workspace.name] = workspace.monitor.name
		end
	end
	pins = {}
	for _, window in ipairs(hl.get_windows({ mapped = true })) do
		if window.pinned and window.monitor then
			pins[key(window)] = window.monitor.name
		end
	end
end

local function area_text(monitor)
	local area = geometry.area(monitor)
	return ("%d %d %d %d"):format(area.x, area.y, area.width, area.height)
end

-- A pinned window that was already on the monitor its workspace moves to: Hyprland shifts it as if it
-- had come from the other one, off the screen.
local function unshift(window, entry)
	local shift, rect = entry.shift, geometry.window_frame(window, true)
	entry.shift = nil
	local area = geometry.area(window.monitor)
	if rect.x + rect.width / 2 < 0 or rect.x + rect.width / 2 > area.monitor_width
		or rect.y + rect.height / 2 < 0 or rect.y + rect.height / 2 > area.monitor_height then
		rect.x, rect.y = rect.x - shift.x, rect.y - shift.y
		entry.rect = rect
	end
end

local function look()
	looked = looked + 1
	for id, entry in pairs(waiting) do
		local window = hl.get_window("address:" .. entry.address)
		if entry.shift and window and window.monitor then
			unshift(window, entry)
		end
		if not window or key(window) ~= id or not window.mapped or not window.monitor or not window.workspace
			or window.workspace.name == parking or (window.monitor.name == entry.from.name and not entry.rect) then
			waiting[id] = nil
		elseif geometry.is_fullscreen(window) then
			entry.fullscreen = true -- its own frame is fitted when it leaves
		elseif not window.floating then
			waiting[id] = nil
		else
			entry.fullscreen = nil
			local area = area_text(window.monitor)
			if entry.area ~= area and (not entry.set or geometry.same_frame(window, entry.set)) then
				memory[id] = memory[id] or {}
				entry.area, entry.set = area, nil
				geometry.refit(window, entry, memory[id])
			elseif not entry.set then
				-- Where it ended up, once the application has accepted its size.
				entry.set = geometry.window_frame(window)
				memory[id].last = { monitor = window.monitor.name, rect = geometry.window_frame(window, true) }
			end
		end
	end
	learn()
	if looked >= looks then
		timer:set_enabled(false)
		timer = nil
		for id, entry in pairs(waiting) do
			if not entry.fullscreen then
				waiting[id] = nil
			end
		end
	end
end

local function start()
	looked = 0
	if timer then
		return
	end
	timer = hl.timer(function()
		timer = hl.timer(look, { timeout = look_every, type = "repeat" })
		look()
	end, { timeout = first_look, type = "oneshot" })
end

local function moved(workspace)
	if not workspace or not workspace.monitor or workspace.name == parking then
		return
	end
	local from, to = homes[workspace.name], workspace.monitor.name
	homes[workspace.name] = to
	if not from or from == to or not monitors[from] then
		return
	end
	for _, window in ipairs(hl.get_windows({ mapped = true })) do
		if window.workspace and window.workspace.name == workspace.name then
			local id = key(window)
			local entry = waiting[id]
			if window.pinned and pins[id] == to then
				local shift = entry and entry.shift or { x = 0, y = 0 }
				shift.x = shift.x + monitors[to].left - monitors[from].left
				shift.y = shift.y + monitors[to].top - monitors[from].top
				waiting[id] = { address = window.address, from = monitors[to], shift = shift }
			elseif entry and not entry.set then
				-- Moved again before settling: both count as one, from the first monitor.
				entry.area = nil
			else
				waiting[id] = { address = window.address, from = monitors[from] }
			end
		end
	end
	start()
end

-- Send the active window to a workspace, fitting it if that one is on another monitor.
function fit.send(workspace)
	local window = hl.get_active_window()
	local from = window and window.monitor and window.monitor.name
	-- In fullscreen its own frame is only known when it leaves.
	local rect = from and not geometry.is_fullscreen(window) and geometry.window_frame(window, true) or nil
	local client = from and window.fullscreen_client
	learn()
	hl.dispatch(hl.dsp.window.move({ workspace = workspace }))
	window = from and hl.get_window("address:" .. window.address)
	-- Hyprland flips whether a floating window calls itself maximised every time it is sent.
	if window and rect and window.floating and window.fullscreen_client ~= client then
		hl.dispatch(hl.dsp.window.fullscreen_state({ window = "address:" .. window.address, internal = 0, client = client }))
	end
	if not window or not window.monitor or window.monitor.name == from or window.pinned then
		return
	end
	local entry = waiting[key(window)]
	if entry and not entry.set then
		entry.area = nil
	else
		waiting[key(window)] = { address = window.address, from = monitors[from], rect = rect }
	end
	start()
end

function fit.setup()
	learn()
	hl.on("workspace.move_to_monitor", moved)
	for _, event in ipairs({ "config.reloaded", "monitor.layout_changed", "workspace.created", "layer.opened", "window.pin" }) do
		hl.on(event, learn)
	end
	hl.on("window.fullscreen", function(window)
		if window and waiting[key(window)] then
			start()
		end
	end)
	hl.on("window.close", function(window)
		if window then
			waiting[key(window)], memory[key(window)] = nil, nil
		end
	end)
end

return fit
