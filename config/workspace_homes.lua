-- Which monitor each workspace belongs to. With the external monitor connected, 1-10 are there and
-- the laptop keeps its extra ones; on its own, the laptop has them all (Hyprland ignores the rules of
-- a monitor that is not connected and hands its workspaces to the one that stays).
local config = require("config.variable")

local homes = { extras = { "K:extra", "L:extraOne", "M:extraTwo" } }

local is_extra = {}
for _, name in ipairs(homes.extras) do
	is_extra[name] = true
end

local function selector(name)
	return name:match("^%d+$") and name or "name:" .. name
end

-- Hyprland already moves the workspaces that have a rule; this moves the rest and brings back the one
-- that was in use on the laptop (`in_use`), which would stay hidden behind an empty workspace 1.
function homes.gather(in_use)
	local external = hl.get_monitor(config.external_monitor)
	local laptop = hl.get_monitor(config.laptop_monitor)
	if not external or not laptop then
		return
	end
	local shown = laptop.active_workspace and laptop.active_workspace.name
	if shown and not is_extra[shown] then
		in_use = shown
		-- Before its workspace leaves, or Hyprland would open a new numbered one there.
		hl.dispatch(hl.dsp.focus({ workspace = selector(homes.extras[1]) }))
	end
	for _, workspace in ipairs(hl.get_workspaces()) do
		local target = is_extra[workspace.name] and laptop or external
		if not workspace.special and workspace.monitor and workspace.monitor.name ~= target.name then
			hl.dispatch(hl.dsp.workspace.move({ workspace = selector(workspace.name), monitor = target.name }))
		end
	end
	if in_use and not is_extra[in_use] and hl.get_workspace(selector(in_use)) then
		hl.dispatch(hl.dsp.focus({ workspace = selector(in_use) }))
	end
end

function homes.setup()
	for i = 1, 10 do
		if i ~= 1 and i ~= 4 then -- those two have more to say in config/workspace.lua
			hl.workspace_rule({ workspace = tostring(i), monitor = config.external_monitor })
		end
	end
	local in_use, pending
	hl.on("monitor.layout_changed", function()
		-- The first news of a monitor being connected: it has no workspace yet, and the laptop still
		-- shows what it did.
		local external = hl.get_monitor(config.external_monitor)
		local laptop = hl.get_monitor(config.laptop_monitor)
		if laptop and laptop.active_workspace and not (external and external.active_workspace) then
			in_use = laptop.active_workspace.name
		end
	end)
	hl.on("monitor.added", function(monitor)
		if not monitor or monitor.name ~= config.external_monitor then
			return
		end
		if pending then
			pending:set_enabled(false)
		end
		-- Once Hyprland has finished placing the monitor.
		pending = hl.timer(function()
			pending = nil
			homes.gather(in_use)
		end, { timeout = 300, type = "oneshot" })
	end)
end

return homes
