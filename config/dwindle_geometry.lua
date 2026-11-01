-- Reconstruct a slicing tree from a completed, non-overlapping Snap layout.
local M = {}
local tolerance = 3
local function bounds(items)
    local r={x=math.huge,y=math.huge,right=-math.huge,bottom=-math.huge}
    for _,v in ipairs(items) do
        r.x=math.min(r.x,v.x);r.y=math.min(r.y,v.y)
        r.right=math.max(r.right,v.x+v.width);r.bottom=math.max(r.bottom,v.y+v.height)
    end
    r.width=r.right-r.x;r.height=r.bottom-r.y
    return r
end
local function close(a,b)return math.abs(a-b)<=tolerance end
local function split(items,area)
    if #items==1 then
        local w=items[1]
        if close(w.x,area.x) and close(w.y,area.y) and close(w.width,area.width) and close(w.height,area.height) then return {window=w} end
        return nil
    end
    for _,axis in ipairs({'x','y'}) do
        local size=axis=='x' and 'width' or 'height'
        for _,item in ipairs(items) do
            local cut=item[axis]+item[size]
            if cut>area[axis]+tolerance and cut<area[axis]+area[size]-tolerance then
                local left,right={},{}
                for _,w in ipairs(items) do
                    if w[axis]+w[size]<=cut+tolerance then left[#left+1]=w
                    elseif w[axis]>=cut-tolerance then right[#right+1]=w end
                end
                if #left>0 and #right>0 and #left+#right==#items then
                    local a,b=bounds(left),bounds(right)
                    local ratio=(cut-area[axis])/area[size]
                    if ratio>=.05 and ratio<=.95 and close(a[axis]+a[size],b[axis]) then
                        local l,r=split(left,a),split(right,b)
                        if l and r then return {left=l,right=r,direction=axis=='x' and 'r' or 'd',ratio=ratio} end
                    end
                end
            end
        end
    end
end
function M.plan(items,area)
    if #items<2 then return nil end
    local box=bounds(items)
    if not close(box.x,area.x) or not close(box.y,area.y) or not close(box.width,area.width) or not close(box.height,area.height) then return nil end
    local total=0
    for i,a in ipairs(items) do
        total=total+a.width*a.height
        for j=i+1,#items do
            local b=items[j]
            if math.min(a.x+a.width,b.x+b.width)-math.max(a.x,b.x)>tolerance
                and math.min(a.y+a.height,b.y+b.height)-math.max(a.y,b.y)>tolerance then return nil end
        end
    end
    if math.abs(total-area.width*area.height)>tolerance*(area.width+area.height)*#items then return nil end
    return split(items,box)
end
local function first(node)return node.window or first(node.left)end
function M.apply(tree,tile)
    local function focus(w)hl.dispatch(hl.dsp.focus({window='address:'..w.address}))end
    local function expand(node)
        if node.window then return end
        focus(first(node.left))
        hl.dispatch(hl.dsp.layout('preselect '..node.direction))
        tile(first(node.right))
        hl.exec_scheduled_prop_refresh_immediately()
        focus(first(node.left))
        hl.dispatch(hl.dsp.layout('splitratio '..tostring(node.ratio*2)..' exact'))
        expand(node.left);expand(node.right)
    end
    tile(first(tree));expand(tree)
    hl.dispatch(hl.dsp.layout('preselect none'))
end
return M
