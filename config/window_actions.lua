-- Workspace actions shared by the keyboard shortcuts.
local actions = {}
local layout_rules = {}
local floating_geometry = {}

local function current_workspace()
	return hl.get_active_special_workspace() or hl.get_active_workspace()
end

local function selector(workspace)
	if workspace.name:match("^%d+$") or workspace.name:match("^special:") then
		return workspace.name
	end
	return "name:" .. workspace.name
end

function actions.toggle_floating_all(workspace)
	workspace = workspace or current_workspace()
	if not workspace or workspace.name == "special:quickshell-dock" then
		return
	end
	-- Forget closed windows and reject reused addresses before restoring geometry.
	for address, saved in pairs(floating_geometry) do
		local window = hl.get_window("address:" .. address)
		if not window or window.stable_id ~= saved.stable_id or window.pid ~= saved.pid then
			floating_geometry[address] = nil
		end
	end
	-- Snapshot the matches before moving any layout targets. Every dispatch is
	-- addressed explicitly; changing focus must never affect another window.
	local windows = hl.get_windows({ workspace = selector(workspace), mapped = true })
	local target_floating = true
	for _, window in ipairs(windows) do
		if window.floating then
			target_floating = false
			break
		end
	end
	for _, window in ipairs(windows) do
		if window.mapped and window.floating ~= target_floating then
			local address = "address:" .. window.address
			hl.dispatch(hl.dsp.window.fullscreen_state({ window = address, internal = 0, client = 0 }))
			if not target_floating then
				-- Copy scalars: the live vectors change as the window enters tiling.
				floating_geometry[window.address] = {
					stable_id = window.stable_id,
					pid = window.pid,
					x = window.at.x,
					y = window.at.y,
					width = window.size.x,
					height = window.size.y,
				}
			end
			hl.dispatch(hl.dsp.window.float({ window = address, action = target_floating and "enable" or "disable" }))
			local saved = floating_geometry[window.address]
			if target_floating and saved and window.stable_id == saved.stable_id and window.pid == saved.pid then
				hl.exec_scheduled_prop_refresh_immediately()
				hl.dispatch(hl.dsp.window.resize({ window = address, x = saved.width, y = saved.height }))
				hl.dispatch(hl.dsp.window.move({ window = address, x = saved.x, y = saved.y, relative = false }))
			end
		end
	end
end

function actions.toggle_layout(workspace)
	workspace = workspace or current_workspace()
	if not workspace or workspace.name == "special:quickshell-dock" then
		return
	end
	local target = workspace.tiled_layout == "scrolling" and "dwindle" or "scrolling"
	-- Override only this workspace, including its existing layout rule. Reuse
	-- two rule handles instead of registering another rule on every keypress.
	local rules = layout_rules[workspace.name] or {}
	layout_rules[workspace.name] = rules
	for name, rule in pairs(rules) do
		if name ~= target then
			rule:set_enabled(false)
		end
	end
	if rules[target] then
		rules[target]:set_enabled(true)
	else
		rules[target] = hl.workspace_rule({ workspace = selector(workspace), layout = target })
	end
	hl.exec_scheduled_prop_refresh_immediately()
end

return actions
