-- Workspace actions shared by the keyboard shortcuts.
local actions = {}
local layout_rules = {}
local saved_modes = require("config.workspace_modes")
local layout_modes = saved_modes.load()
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

-- Focus the neighbouring window and, when it floats, bring it to the front:
-- Hyprland moves the focus but leaves overlapping floating windows stacked.
function actions.focus_direction(direction)
	hl.dispatch(hl.dsp.focus({ direction = direction }))
	local window = hl.get_active_window()
	if window and window.floating then
		hl.dispatch(hl.dsp.window.alter_zorder({ window = "address:" .. window.address, mode = "top" }))
	end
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

local function apply_native_layout(workspace, target)
	-- Override only this workspace, including its existing layout rule. Reuse
	-- rule handles instead of registering another rule on every selection.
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

-- Workspaces without an explicit choice use the default from Settings.
local default_layout = require("config.user_settings").default_layout()

function actions.workspace_layout(workspace)
    return workspace and layout_modes[workspace.name] or default_layout
end

function actions.uses_native(workspace)
    local mode = actions.workspace_layout(workspace)
    return mode ~= "auto" and mode ~= "beside"
end

-- The layouts chosen so far, a "mode name" line for each workspace.
function actions.chosen()
    local lines = {}
    for name, mode in pairs(layout_modes) do lines[#lines + 1] = mode .. " " .. name end
    table.sort(lines)
    return table.concat(lines, "\n")
end

local function choose(name, mode)
    layout_modes[name] = mode
    saved_modes.save(actions.chosen())
end

-- After a reload, once the other workspace rules are there: Hyprland forgot the native layouts too.
function actions.restore_layouts()
    for name, mode in pairs(layout_modes) do
        if mode ~= "auto" and mode ~= "beside" then
            layout_rules[name] = { [mode] = hl.workspace_rule({ workspace = selector({ name = name }), layout = mode }) }
        end
    end
end

function actions.default_layout()
    return default_layout
end

-- Called by Quickshell Settings; also makes a native default Hyprland's layout.
function actions.set_default_layout(mode)
    assert(require("config.user_settings").LAYOUTS[mode], "Layout no disponible")
    mode = require("config.user_settings").effective_layout(mode)
    require("config.widget_space").refit(function() default_layout = mode end)
    if mode ~= "auto" and mode ~= "beside" then
        hl.config({ general = { layout = mode } })
    end
end

local function border_size(window, geometry)
    if window.floating and geometry.snap_flush_enabled() then
        for _,tag in ipairs(window.tags or {}) do
            if tag:gsub("%*$","")=="geometry-snap-flush" then return 0 end
        end
    end
    return math.max(0,hl.get_config("general:border_size") or 1)
end

function actions.set_layout(workspace, mode)
    assert(require("config.user_settings").LAYOUTS[mode], "Layout no disponible")
    if not workspace or workspace.name=="special:quickshell-dock" or not workspace.monitor then return end
    local geometry=require("config.window_geometry")
    local monitor=workspace.monitor.id
    local widget_space=require("config.widget_space")
    local floating={auto=true,beside=true}
    local previous=actions.workspace_layout(workspace)
    local snapshots={}
    local all_floating=true
    for _,w in ipairs(hl.get_windows({workspace=selector(workspace),mapped=true})) do
        if geometry.can_manage(w, true) and w.monitor.id==monitor then
            all_floating=all_floating and w.floating
            -- Tiled allocation already contains Hyprbar; floating client
            -- geometry excludes its external title bar.
            local bar=w.floating and geometry.hyprbar_height(w) or 0
            local border=border_size(w,geometry)
            snapshots[#snapshots+1]={address=w.address,pid=w.pid,stable_id=w.stable_id,
                floating=w.floating,x=w.at.x-border,y=w.at.y-bar-border,width=w.size.x+2*border,height=w.size.y+bar+2*border}
        end
    end
    local plan
    local dwindle=require("config.dwindle_geometry")
    if all_floating and floating[previous] and mode=="dwindle" then
        plan=dwindle.plan(snapshots,geometry.area(workspace.monitor,true,workspace))
    end
    local focused=hl.get_active_window and hl.get_active_window()
    -- Quickshell keeps the bar's layout and the Snap picker up to date with it.
    hl.dispatch(hl.dsp.event("workspace-layout,"..mode.." "..workspace.name))
    -- From one floating layout to the other the windows stay floating: only their room changes.
    if all_floating and floating[previous] and floating[mode] and previous~=mode then
        widget_space.refit(function() choose(workspace.name,mode) end,workspace)
        return
    end
    local whole=geometry.area(workspace.monitor)
    choose(workspace.name,mode)
    if not floating[mode] then apply_native_layout(workspace,mode) end
    local function convert(saved)
        local address="address:"..saved.address
        local w=hl.get_window(address)
        if w and w.mapped and w.pid==saved.pid and w.stable_id==saved.stable_id
            and w.monitor and w.monitor.id==monitor and w.workspace and w.workspace.name==workspace.name
            and geometry.can_manage(w, true) then
            geometry.cancel_pending(w)
            geometry.on_snap(w)
            hl.dispatch(hl.dsp.window.fullscreen_state({window=address,internal=0,client=0}))
            if floating[mode] then geometry.release_snap(w) end
            hl.dispatch(hl.dsp.window.float({window=address,action=floating[mode] and "enable" or "disable"}))
            if floating[mode] then
                hl.exec_scheduled_prop_refresh_immediately()
                local bar,border=geometry.hyprbar_height(w),border_size(w,geometry)
                hl.dispatch(hl.dsp.window.resize({window=address,x=math.max(1,saved.width-2*border),y=math.max(1,saved.height-bar-2*border)}))
                hl.dispatch(hl.dsp.window.move({window=address,x=saved.x+border,y=saved.y+bar+border,relative=false}))
                -- Tiled windows filled the monitor: keep their shares in the room beside the widget.
                if geometry.beside_widget(w) and not saved.floating then
                    geometry.on_placed(w,true)
                    geometry.fit_area(w,whole)
                end
                if geometry.on_placed then geometry.on_placed(w,false) end
            end
        end
    end
    if plan then dwindle.apply(plan,convert)
    else for _,saved in ipairs(snapshots) do convert(saved) end end
    hl.exec_scheduled_prop_refresh_immediately()
    if plan and focused and focused.mapped and focused.workspace and focused.workspace.name==workspace.name then
        hl.dispatch(hl.dsp.focus({window="address:"..focused.address}))
    end
end

function actions.toggle_layout(workspace)
    workspace=workspace or current_workspace()
    if workspace then actions.set_layout(workspace,workspace.tiled_layout=="scrolling" and "dwindle" or "scrolling") end
end

return actions
