-- Room for the desktop widgets (TickTick's countdowns): the "beside" layout is the floating one, but
-- opens, snaps and completes windows in what is left of the monitor beside them.
-- Quickshell sends the pixels each widget takes from the left and the right edge of its monitor; one
-- in the middle takes none, and then this layout is the same as the floating one.
local M = { spaces = {} }
local known = false

local function actions() return require("config.window_actions") end
local function geometry() return require("config.window_geometry") end

function M.insets(monitor, workspace)
	local space = monitor and workspace and M.spaces[monitor.name]
	if not space or actions().workspace_layout(workspace) ~= "beside" then return 0, 0 end
	return space[1], space[2]
end

-- Run `change` and fit the floating windows whose area it changed, of one workspace or of all.
function M.refit(change, workspace, forget)
	local before = {}
	for _, window in ipairs(hl.get_windows({ mapped = true })) do
		if window.monitor and window.workspace and (not workspace or (window.workspace.name == workspace.name
			and window.monitor.id == workspace.monitor.id)) then
			before[#before + 1] = { window = window, area = geometry().area(window.monitor, false, window.workspace) }
		end
	end
	change()
	for _, entry in ipairs(before) do
		local window, old = entry.window, entry.area
		local area = window.monitor and window.workspace and geometry().area(window.monitor, false, window.workspace)
		if area and not actions().uses_native(window.workspace) and (area.x ~= old.x or area.width ~= old.width) then
			-- Right after a reload the old area is not known: the windows are already in their place.
			geometry().fit_area(window, not forget and old or nil)
		end
	end
end

-- Whether a monitor shows a widget, even one that takes no side. Only there is the layout offered.
function M.on(name) return M.spaces[name] ~= nil end

-- spaces: { [monitor name] = { left, right } }, for the monitors that show a widget. Returns the layouts chosen, as "name\tmode" lines.
function M.update(spaces)
	M.refit(function() M.spaces = spaces end, nil, not known)
	known = true
	return actions().chosen()
end

-- A window sent to another workspace of the same monitor may have more or less room there.
function M.setup()
	hl.on("window.move_to_workspace", function(window)
		if not window then return end
		local selector, id = "address:" .. window.address, window.stable_id
		hl.timer(function()
			local current = hl.get_window(selector)
			local bridge = hl.plugin and hl.plugin.quickshell_snap
			-- One being dragged is fitted when it is dropped.
			local drag = bridge and bridge.drag_state and bridge.drag_state()
			if current and current.stable_id == id and current.workspace and not actions().uses_native(current.workspace)
				and not (drag and drag.address == current.address) and geometry().outgrown(current) then
				geometry().fit_area(current)
			end
		end, { timeout = 60, type = "oneshot" })
	end)
end

return M
