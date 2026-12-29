-- The strip of workspaces at the side of a monitor (dots/quickshell/modules/stage). While it is fixed,
-- a layer of the shell reserves its room: tiled windows follow by themselves and the floating ones are
-- fitted here. It also receives the windows dropped on a workspace of the strip.
local geometry = require("config.window_geometry")

local M = { spaces = {} }
local fitted -- monitor -> the space its windows were last fitted to; nil until the shell speaks
local look_every, looks = 50, 40
local space_layer = "quickshell-stage-space"

local function number(value)
	return type(value) == "string" and tonumber(value, 16) or value
end

local function room(space)
	return space and space[1] or 0, space and space[2] or 0
end

-- The layer appears or goes away a moment after the setting changes.
local function settled(monitor, space)
	local left, right = room(space)
	return (#hl.get_layers({ monitor = monitor, namespace = space_layer }) > 0) == (left + right > 0)
end

-- What the monitor was like with the space it gave before.
local function earlier(monitor, before, now)
	local left, right = room(before)
	local new_left, new_right = room(now)
	local reserved = monitor.reserved
	return {
		name = monitor.name, x = monitor.x, y = monitor.y, width = monitor.width, height = monitor.height,
		scale = monitor.scale, transform = monitor.transform,
		reserved = { left = reserved.left - new_left + left, right = reserved.right - new_right + right, top = reserved.top, bottom = reserved.bottom },
	}
end

local function fit(name, before, now)
	local monitor = hl.get_monitor(name)
	if not monitor then return end
	local old = earlier(monitor, before, now)
	for _, window in ipairs(hl.get_windows({ mapped = true })) do
		if window.monitor and window.monitor.id == monitor.id and window.workspace
			and not geometry.uses_native_layout(window.workspace) then
			geometry.fit_area(window, geometry.area(old, false, window.workspace), true)
		end
	end
end

-- Once the layer has followed, from the space the windows were last fitted to: changing it twice in a
-- row is a single change.
local function follow(name)
	local tries = 0
	local function look()
		tries = tries + 1
		local before, now = fitted[name], M.spaces[name]
		local left, right = room(before)
		local new_left, new_right = room(now)
		if left == new_left and right == new_right then return end
		if hl.get_monitor(name) and settled(name, now) then
			fitted[name] = now
			fit(name, before, now)
		elseif tries < looks then
			hl.timer(look, { timeout = look_every, type = "oneshot" })
		else
			fitted[name] = now
		end
	end
	hl.timer(look, { timeout = look_every, type = "oneshot" })
end

-- spaces: { [monitor name] = { left, right } }, for the monitors where the strip is fixed.
function M.update(spaces)
	local before = M.spaces
	M.spaces = spaces
	-- Right after a reload the windows are already in their place.
	if not fitted then
		fitted = {}
		for name, space in pairs(spaces) do fitted[name] = space end
		return "ok"
	end
	for _, list in ipairs({ before, spaces }) do
		for name in pairs(list) do follow(name) end
	end
	return "ok"
end

-- Send the window just dropped on the strip to `workspace`, back in the place it was dragged from.
-- request: address, pid, stable, and the workspace as Hyprland selects it.
function M.send(request)
	local selector = "address:" .. request.address
	local window = hl.get_window(selector)
	if not window or not window.mapped or window.pinned or not window.workspace
		or window.pid ~= request.pid or number(window.stable_id) ~= request.stable
		or window.workspace.name == "special:quickshell-dock" then
		return "gone"
	end
	local origin = geometry.drag_origin(window)
	-- The drag is over: nothing else may place it.
	if geometry.on_snap then geometry.on_snap(window) end
	hl.dispatch(hl.dsp.window.move({ window = selector, workspace = request.workspace, follow = false }))
	hl.exec_scheduled_prop_refresh_immediately()
	window = hl.get_window(selector)
	if window and window.floating and window.workspace and not geometry.uses_native_layout(window.workspace) then
		geometry.deliver(window, origin)
	end
	return "ok"
end

return M
