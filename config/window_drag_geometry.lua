-- Restore arranged floating windows while a real compositor MOVE is in progress.
-- Policy lives in Lua; the native bridge only observes and re-anchors that grab.
local tracker = {}
function tracker.attach(g,ops)
    local placed,detached={},{}
    local gesture,timer
    local placement=require('config.window_placement')
    -- Lua windows expose stable IDs as hexadecimal strings on 0.57, while
    -- the native drag bridge returns the same ID as an integer.
    local function stable(value)
        if type(value)=='number' then return value end
        if type(value)=='string' and value:match('^%x+$') then return tonumber(value,16) end
        return nil
    end
    local function identity(w,r)
        local id=w and stable(w.stable_id)
        return id~=nil and r and w.pid==r.pid and id==stable(r.stable_id)
    end
    local function record(w)
        return {pid=w.pid,stable_id=w.stable_id,rect=ops.frame(w),
            source={monitor=w.monitor.id,workspace=w.workspace.name}}
    end
    function g.is_detached(w) return w and identity(w,detached[w.address]) or false end
    local function eligible(w)
        return ops.live(w) and w.floating and not w.hidden and w.accepts_input~=false
            and not w.pinned and not g.uses_native_layout(w.workspace) and not g.has_explicit_placement(w)
            and not g.is_fullscreen(w) and not g.auxiliary(w)
    end
    local free_tag='geometry-free-floating'
    local function is_free(w)
        for _,tag in ipairs(w.tags or {}) do if tag:gsub('%*$','')==free_tag then return true end end
        return false
    end
    function g.is_arranged(w) return w and not is_free(w) and identity(w,placed[w.address]) or false end
    function g.on_placed(w,arranged)
        if arranged==false then
            placed[w.address]=nil
            if not is_free(w) then hl.dispatch(hl.dsp.window.tag({window='address:'..w.address,tag='+'..free_tag})) end
        elseif eligible(w) and not g.is_detached(w) then
            if is_free(w) then hl.dispatch(hl.dsp.window.tag({window='address:'..w.address,tag='-'..free_tag})) end
            placed[w.address]=record(w)
        end
    end
    function g.forget_drag(w)
        if identity(w,placed[w.address]) then placed[w.address]=nil end
        -- The close event may have PID -1 after the client disconnects.
        local r=detached[w.address]
        if r and r.stable_id==w.stable_id then detached[w.address]=nil end
    end
    function g.on_snap(w)
        detached[w.address]=nil
        if gesture and identity(w,gesture) and gesture.address==w.address then gesture.cancelled=true end
    end
    local function size_matches(w,r)
        local rect=ops.frame(w)
        return math.abs(rect.width-r.width)<=3 and math.abs(rect.height-r.height)<=3
    end
    -- Seed edge-aligned layout cells on reload without resizing existing apps.
    function g.seed_drag()
        for _,w in ipairs(hl.get_windows({mapped=true})) do
            if eligible(w) and not g.is_detached(w) and not is_free(w) then
                local flush=false
                for _,tag in ipairs(w.tags or {}) do
                    if tag:gsub('%*$','')=='geometry-snap-flush' then flush=true end
                end
                local r,a=ops.frame(w),g.area(w.monitor,flush)
                local horizontal=math.abs(r.x-a.x)<=3 or math.abs(r.x+r.width-a.x-a.width)<=3
                local vertical=math.abs(r.y-a.y)<=3 or math.abs(r.y+r.height-a.y-a.height)<=3
                -- A normal 80% frame may reach a corner in a cascade; it
                -- is still free, not a Snap cell to restore/reflow on drag.
                local free_size=math.abs(r.width-math.min(math.floor(a.monitor_width*g.ratio),a.width))<=3
                    and math.abs(r.height-math.min(math.floor(a.monitor_height*g.ratio),a.height))<=3
                if not free_size and ((horizontal and (vertical or r.width<a.width*.7))
                    or (vertical and r.height<a.height*.7)) then placed[w.address]=record(w) end
            end
        end
        if not timer then timer=hl.timer(g.poll_drag,{timeout=40,type='repeat'}) end
    end
    local function reflow(source)
        local windows,obstacles={},{}
        local monitor
        for _,w in ipairs(hl.get_windows({mapped=true})) do
            if ops.live(w) and w.monitor.id==source.monitor and w.workspace.name==source.workspace and not w.hidden then
                if g.is_fullscreen(w) then return end
                if w.pinned then obstacles[#obstacles+1]=ops.frame(w)
                elseif eligible(w) and not g.is_detached(w) and g.is_arranged(w) then
                    local r=placed[w.address]
                    -- A manual resize or a different identity is never claimed.
                    if not identity(w,r) or not size_matches(w,r.rect) then return end
                    windows[#windows+1]=w;monitor=w.monitor
                end
            end
        end
        if #windows==0 then return end
        table.sort(windows,function(a,b)
            if a.at.y~=b.at.y then return a.at.y<b.at.y end
            if a.at.x~=b.at.x then return a.at.x<b.at.x end
            return a.address<b.address
        end)
        local flush=g.snap_flush_enabled and g.snap_flush_enabled()
        local gap=flush and 0 or 12
        local area=g.area(monitor,flush)
        local free=placement.free(area,obstacles,gap)
        if not free[1] then return end
        local cells=placement.grid(free[1],#windows,gap)
        for i,w in ipairs(windows) do
            if flush then
                local r=cells[i]
                g.snap(w,monitor,(r.x-area.x)/area.width,(r.y-area.y)/area.height,r.width/area.width,r.height/area.height,false)
            else ops.place(w,cells[i]) end
        end
    end
    local function restore(w,state,bridge)
        local a=g.area(w.monitor)
        local width=math.min(math.floor(a.monitor_width*g.ratio),a.width)
        local height=math.min(math.floor(a.monitor_height*g.ratio),a.height)
        local rect={x=state.x-gesture.grab_x*width,y=state.y-gesture.grab_y*height,width=width,height=height}
        g.cancel_pending(w)
        ops.place(w,rect,false)
        -- Keep the pointer's relative position as the frame changes. Without
        -- rebasing, Hyprland would reuse the old cell's origin on the next move.
        bridge.rebase_drag(w.address,w.pid,w.stable_id)
        gesture.monitor=w.monitor.id
        gesture.restored=ops.frame(w)
    end
    local function finish()
        if not gesture then return end
        local ended=gesture;gesture=nil
        if not ended.detached or ended.cancelled then return end
        local w=hl.get_window('address:'..ended.address)
        if not identity(w,ended) or not eligible(w) or not g.is_detached(w)
            or not size_matches(w,ended.restored) then return end
        -- A free drop keeps its chosen position, clamped to this monitor only.
        local r=ops.frame(w)
        ops.place(w,r,false)
    end
    function g.update_drag(state,bridge)
        if not state then finish();return end
        if gesture and (gesture.address~=state.address or not identity(state,gesture)) then finish() end
        local w=hl.get_window('address:'..state.address)
        if not identity(w,state) or not eligible(w) then return end
        if not gesture then
            local r=placed[w.address]
            gesture={address=w.address,pid=w.pid,stable_id=w.stable_id,
                source=identity(w,r) and r.source or {monitor=w.monitor.id,workspace=w.workspace.name},
                skip=not identity(w,r) or not size_matches(w,r.rect)}
            if gesture.skip then return end
            local current=ops.frame(w)
            gesture.grab_x=math.max(0,math.min(1,(state.x-current.x)/current.width))
            gesture.grab_y=math.max(0,math.min(1,(state.y-current.y)/current.height))
            gesture.start_x=state.x;gesture.start_y=state.y
        end
        if gesture.skip or gesture.cancelled then return end
        if not state.moved or (not gesture.detached and (state.x-gesture.start_x)^2+(state.y-gesture.start_y)^2<64) then return end
        if not gesture.detached then
            gesture.detached=true;detached[w.address]=record(w);placed[w.address]=nil
            restore(w,state,bridge)
            reflow(gesture.source)
        elseif gesture.monitor~=w.monitor.id then restore(w,state,bridge) end
    end
    function g.poll_drag()
        local bridge=hl.plugin and hl.plugin.quickshell_snap
        if bridge and bridge.drag_state and bridge.rebase_drag then g.update_drag(bridge.drag_state(),bridge) end
    end
end
return tracker
