-- Restore arranged floating windows while a real compositor MOVE is in progress.
-- Policy lives in Lua; the native bridge only observes and re-anchors that grab.
local tracker = {}
function tracker.attach(g,ops)
    local placed,detached={},{}
    local gesture,timer
    -- Leaving a Snap cell morphs the frame to the free size over this many 16 ms ticks (0 = at once)
    -- instead of jumping, keeping the pointer at the same relative spot inside the window.
    g.restore_steps=g.restore_steps or 12
    local animation
    local origin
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
    -- Where the window of the last drag was before it: its frame, and its Snap zone if it had one.
    function g.drag_origin(w)
        return w and origin and origin.address==w.address and identity(w,origin) and origin or nil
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
    local function stop_animation()
        local run=animation;animation=nil
        if run and run.timer then run.timer:set_enabled(false) end
        if gesture then gesture.animating=nil end
    end
    function g.forget_drag(w)
        if animation and animation.address==w.address then stop_animation() end
        if identity(w,placed[w.address]) then placed[w.address]=nil end
        -- The close event may have PID -1 after the client disconnects.
        local r=detached[w.address]
        if r and r.stable_id==w.stable_id then detached[w.address]=nil end
    end
    function g.on_snap(w)
        detached[w.address]=nil
        if gesture and identity(w,gesture) and gesture.address==w.address then gesture.cancelled=true;stop_animation() end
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
                local r,a=ops.frame(w),g.area(w.monitor,flush,w.workspace)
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
        local monitor,workspace
        for _,w in ipairs(hl.get_windows({mapped=true})) do
            if ops.live(w) and w.monitor.id==source.monitor and w.workspace.name==source.workspace and not w.hidden then
                if g.is_fullscreen(w) then return end
                if w.pinned then obstacles[#obstacles+1]=ops.frame(w)
                elseif eligible(w) and not g.is_detached(w) and g.is_arranged(w) then
                    local r=placed[w.address]
                    -- A manual resize or a different identity is never claimed.
                    if not identity(w,r) or not size_matches(w,r.rect) then return end
                    windows[#windows+1]=w;monitor=w.monitor;workspace=w.workspace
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
        local area=g.area(monitor,flush,workspace)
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
    local function free_size(w)
        local a=g.area(w.monitor,false,w.workspace)
        return math.min(math.floor(a.monitor_width*g.ratio),a.width),math.min(math.floor(a.monitor_height*g.ratio),a.height)
    end
    -- The final placement: the free size, clamped to the monitor, with the pointer's grab point kept.
    local function settle(w,pointer,bridge)
        local width,height=free_size(w)
        local rect={x=pointer.x-gesture.grab_x*width,y=pointer.y-gesture.grab_y*height,width=width,height=height}
        g.cancel_pending(w)
        ops.place(w,rect,false)
        -- Keep the pointer's relative position as the frame changes. Without
        -- rebasing, Hyprland would reuse the old cell's origin on the next move.
        bridge.rebase_drag(w.address,w.pid,w.stable_id)
        gesture.monitor=w.monitor.id
        gesture.restored=ops.frame(w)
    end
    local function complete_animation(w,bridge)
        local run=animation
        if not run then return end
        stop_animation()
        settle(w,run.pointer,bridge)
    end
    -- One frame of the morph: a size between the two, placed so the pointer keeps its fraction of it.
    local function morph(w,run,bridge,width,height)
        local a,bar=g.area(w.monitor,false,w.workspace),g.hyprbar_height(w)
        local selector='address:'..w.address
        local cw=math.max(1,math.floor(math.min(width,a.width)))
        local ch=math.max(1,math.floor(math.min(height,a.height)-bar))
        local x=math.max(a.x,math.min(run.pointer.x-gesture.grab_x*width,a.x+a.width-cw))
        local y=math.max(a.y,math.min(run.pointer.y-gesture.grab_y*height,a.y+a.height-ch-bar))
        hl.dispatch(hl.dsp.window.resize({window=selector,x=cw,y=ch}))
        hl.dispatch(hl.dsp.window.move({window=selector,x=math.floor(x),y=math.floor(y+bar),relative=false}))
        bridge.rebase_drag(w.address,w.pid,w.stable_id)
    end
    local function tick(run,bridge)
        if animation~=run then return end
        local w=hl.get_window('address:'..run.address)
        if not gesture or not gesture.animating or not identity(w,gesture) or not eligible(w) then stop_animation();return end
        local state=bridge.drag_state and bridge.drag_state()
        -- The button was released between two polls: land on the final frame and let finish() close the gesture.
        if bridge.drag_state and not state then complete_animation(w,bridge);return end
        if state and state.address==w.address then run.pointer={x=state.x,y=state.y} end
        run.step=run.step+1
        if run.step>=g.restore_steps then complete_animation(w,bridge);return end
        local eased=1-(1-run.step/g.restore_steps)^3
        morph(w,run,bridge,run.from.width+(run.to.width-run.from.width)*eased,
            run.from.height+(run.to.height-run.from.height)*eased)
    end
    local function restore(w,state,bridge)
        stop_animation()
        local from=ops.frame(w)
        local width,height=free_size(w)
        local pointer={x=state.x,y=state.y}
        gesture.monitor=w.monitor.id
        if (g.restore_steps or 0)<=0 or (math.abs(from.width-width)<=3 and math.abs(from.height-height)<=3) then
            settle(w,pointer,bridge);return
        end
        local run={address=w.address,from=from,to={width=width,height=height},step=0,pointer=pointer}
        animation=run;gesture.animating=true
        run.timer=hl.timer(function() tick(run,bridge) end,{timeout=16,type='repeat'})
    end
    local function finish()
        if not gesture then return end
        local ended=gesture
        -- Released mid-morph: the free drop lands on the final frame, never on a half-way one.
        if animation and ended.animating and not ended.cancelled then
            local live_window=hl.get_window('address:'..ended.address)
            if identity(live_window,ended) and eligible(live_window) then complete_animation(live_window,ended.bridge) end
        end
        stop_animation();gesture=nil
        -- A window that was already free is left where it is dropped, unless it covers a widget.
        if ended.moved and not ended.detached and not ended.cancelled then
            local dropped=hl.get_window('address:'..ended.address)
            if identity(dropped,ended) and eligible(dropped) and g.beside_widget(dropped) then g.fit_area(dropped) end
        end
        if not ended.detached or ended.cancelled then return end
        local w=hl.get_window('address:'..ended.address)
        if not ended.restored or not identity(w,ended) or not eligible(w) or not g.is_detached(w)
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
            origin={address=w.address,pid=w.pid,stable_id=w.stable_id,monitor=w.monitor.id,rect=ops.frame(w)}
            for _,tag in ipairs(w.tags or {}) do origin.zone=ops.zone and ops.zone(tag) or origin.zone end
            gesture={address=w.address,pid=w.pid,stable_id=w.stable_id,bridge=bridge,
                source=identity(w,r) and r.source or {monitor=w.monitor.id,workspace=w.workspace.name},
                skip=not identity(w,r) or not size_matches(w,r.rect)}
            if gesture.skip then return end
            local current=ops.frame(w)
            gesture.grab_x=math.max(0,math.min(1,(state.x-current.x)/current.width))
            gesture.grab_y=math.max(0,math.min(1,(state.y-current.y)/current.height))
            gesture.start_x=state.x;gesture.start_y=state.y
        end
        if state.moved then gesture.moved=true end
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
