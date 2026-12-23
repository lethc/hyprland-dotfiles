-- What happens when a window is dropped on a zone of the Snap picker, in a single step: every window
-- with only one possible place moves at once, in the same frame. Quickshell calls it when the button
-- is released and shows Snap Assist with what it returns, when there is still something to choose.
local geometry = require("config.window_geometry")

local snap = {}

local function number(value)
	return type(value) == "string" and tonumber(value, 16) or value
end

local function overlap(a, b)
	local e = 0.00001
	return a[1] < b[1] + b[3] - e and a[1] + a[3] > b[1] + e and a[2] < b[2] + b[4] - e and a[2] + a[4] > b[2] + e
end

local function json(value)
	if type(value) == "table" then
		local parts = {}
		if value[1] ~= nil or next(value) == nil then
			for _, item in ipairs(value) do parts[#parts + 1] = json(item) end
			return "[" .. table.concat(parts, ",") .. "]"
		end
		for key, item in pairs(value) do parts[#parts + 1] = json(key) .. ":" .. json(item) end
		return "{" .. table.concat(parts, ",") .. "}"
	elseif type(value) == "string" then
		return '"' .. value:gsub('[%c\\"]', function(c) return ("\\u%04x"):format(c:byte()) end) .. '"'
	elseif type(value) == "number" then
		return value == math.floor(value) and ("%d"):format(value) or ("%.17g"):format(value)
	end
	return tostring(value)
end

local function describe(window)
	return {
		address = window.address:match("^0x") and window.address or "0x" .. window.address,
		expectedPid = window.pid,
		stableId = number(window.stable_id),
		title = window.title or "",
		appId = window.class or "",
	}
end

-- The other windows of the workspace that may take a zone, the last used first.
local function candidates(window, monitor)
	local list = {}
	for _, other in ipairs(hl.get_windows({ mapped = true })) do
		if other.address ~= window.address and other.mapped and not other.hidden and not other.pinned
			and other.accepts_input ~= false and other.monitor and other.monitor.id == monitor.id
			and other.workspace and other.workspace.name == window.workspace.name then
			list[#list + 1] = other
		end
	end
	local function rank(other)
		local value = other.focus_history_id
		return value and value >= 0 and value or math.huge
	end
	table.sort(list, function(a, b)
		if rank(a) ~= rank(b) then return rank(a) < rank(b) end
		return a.address < b.address
	end)
	return list
end

-- request: address, pid, stable and monitor of the drag, the `zone` chosen and all the `zones` of its
-- layout, as { x, y, width, height } fractions. Returns JSON: { ok, context } or { ok = false, error }.
function snap.drop(request)
	local selector = "address:" .. request.address
	local window, monitor = hl.get_window(selector), hl.get_monitor(request.monitor)
	if not window or not monitor or not window.mapped or window.hidden or not window.monitor
		or not window.workspace or window.workspace.name == "special:quickshell-dock" then
		return json({ ok = false, error = "La ventana o el monitor ya no están disponibles." })
	end
	if window.pid ~= request.pid or number(window.stable_id) ~= request.stable then
		return json({ ok = false, error = "La ventana cambió durante el arrastre." })
	end
	if window.monitor.id ~= monitor.id then
		hl.dispatch(hl.dsp.window.move({ window = selector, monitor = monitor.name, follow = false }))
		hl.exec_scheduled_prop_refresh_immediately()
		window = hl.get_window(selector)
	end
	local zone, free = request.zone, {}
	for _, other in ipairs(request.zones) do
		if not overlap(other, zone) then free[#free + 1] = other end
	end
	local others = window.pinned and {} or candidates(window, monitor)
	if #free == 1 and #others == 1 then
		geometry.snap(others[1], monitor, table.unpack(free[1]))
		free = {}
	end
	geometry.snap(window, monitor, table.unpack(zone))
	hl.dispatch(hl.dsp.focus({ window = selector }))
	if #free == 0 or #others == 0 then
		return json({ ok = true })
	end
	local anchor, list = describe(window), {}
	anchor.at, anchor.size = { window.at.x, window.at.y }, { window.size.x, window.size.y }
	for _, other in ipairs(others) do list[#list + 1] = describe(other) end
	return json({ ok = true, context = {
		monitor = monitor.name, monitorId = monitor.id, workspace = window.workspace.name,
		anchor = anchor, anchorRect = zone, baseZones = request.zones, candidates = list,
	} })
end

return snap
