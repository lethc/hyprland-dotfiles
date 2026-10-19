-- Shared opening geometry, Super+F and Super+Ctrl+C recovery shortcut.
local geometry = { ratio = 0.8 }
local hyprbar_rules = {}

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

function geometry.center(window)
	if not window or not window.mapped or not window.monitor then
		return
	end

	local selector = "address:" .. window.address
	-- Address every action to this window, even if another app has focus.
	hl.dispatch(hl.dsp.window.fullscreen_state({ window = selector, internal = 0, client = 0 }))
	hl.dispatch(hl.dsp.window.float({ window = selector, action = "enable" }))
	hl.exec_scheduled_prop_refresh_immediately()

	local monitor = window.monitor
	local width, height = monitor.width / monitor.scale, monitor.height / monitor.scale
	if monitor.transform % 2 == 1 then
		width, height = height, width
	end
	local reserved = monitor.reserved
	local available_width = width - reserved.left - reserved.right
	local available_height = height - reserved.top - reserved.bottom
	local bar_height = geometry.hyprbar_height(window)
	-- The 80% envelope includes the external title bar, not just app content.
	local target_width = math.min(math.floor(width * geometry.ratio), math.floor(available_width))
	local target_height =
		math.max(1, math.min(math.floor(height * geometry.ratio), math.floor(available_height)) - bar_height)
	hl.dispatch(hl.dsp.window.resize({ window = selector, x = target_width, y = target_height }))

	-- Use the resulting size because clients may impose minimum dimensions.
	local size = window.size
	local x = monitor.x + reserved.left + math.floor((available_width - size.x) / 2)
	local y = monitor.y + reserved.top + math.floor((available_height - size.y - bar_height) / 2) + bar_height
	hl.dispatch(hl.dsp.window.move({ window = selector, x = x, y = y, relative = false }))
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
	if geometry.is_first(window) then
		geometry.center(window)
	end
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

return geometry
