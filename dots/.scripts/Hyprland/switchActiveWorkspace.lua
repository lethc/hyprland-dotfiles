local actions = {}

local function normal(workspace, monitor)
    return workspace and workspace.monitor and workspace.monitor.id == monitor.id
        and workspace.name:sub(1,8) ~= "special:"
end

local function before(a,b)
    local an,bn=tonumber(a.name),tonumber(b.name)
    if an and bn and an ~= bn then return an < bn end
    if (an ~= nil) ~= (bn ~= nil) then return an ~= nil end
    return a.name < b.name
end

-- Include the current space as a pivot even if it has no windows. Other empty
-- spaces are skipped; names and numbers come from the compositor, not 1..10.
function actions.choose(workspaces,monitor,current,direction)
    local ordered,seen={},{}
    for _, workspace in ipairs(workspaces) do
        if normal(workspace,monitor) and (workspace.windows > 0 or workspace.name == current.name) then
            ordered[#ordered+1]=workspace;seen[workspace.name]=true
        end
    end
    if normal(current,monitor) and not seen[current.name] then ordered[#ordered+1]=current end
    table.sort(ordered,before)
    local index
    for i,workspace in ipairs(ordered) do if workspace.name == current.name then index=i;break end end
    if not index or #ordered < 2 then return end
    local step=direction == "up" and 1 or -1
    for offset=1,#ordered-1 do
        local candidate=ordered[(index-1+step*offset)%#ordered+1]
        if candidate.windows > 0 then return candidate end
    end
end

function actions.switch(direction,origin)
    if direction ~= "up" and direction ~= "down" then return end
    local monitor
    if origin == "pointer" then monitor=hl.get_monitor_at_cursor() end
    monitor=monitor or hl.get_active_monitor()
    if not monitor then return end
    local current=hl.get_active_workspace(monitor.name)
    if not current then return end
    local target=actions.choose(hl.get_workspaces(),monitor,current,direction)
    if not target then return end
    -- Resolve again immediately before dispatch. An unplugged output or a
    -- workspace moved to another monitor must not be followed across outputs.
    local output=hl.get_monitor(monitor.name)
    local selector=target.name:match("^%d+$") and target.name or "name:"..target.name
    local workspace=hl.get_workspace(selector)
    if not output or output.id ~= monitor.id or not normal(workspace,output)
        or workspace.id ~= target.id or workspace.windows < 1 then return end
    hl.dispatch(hl.dsp.focus({workspace=selector}))
end

return actions
