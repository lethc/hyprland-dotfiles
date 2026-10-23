-- Rectangle planning only; no compositor state or window mutation here.
local placement = {}
local function right(r) return r.x + r.width end
local function bottom(r) return r.y + r.height end
local function overlaps(a, b)
    return a.x < right(b) and right(a) > b.x and a.y < bottom(b) and bottom(a) > b.y
end
local function contains(a, b)
    return a.x <= b.x and a.y <= b.y and right(a) >= right(b) and bottom(a) >= bottom(b)
end
function placement.free(area, obstacles, gap)
    local free = {area}
    for _, obstacle in ipairs(obstacles) do
        local blocked = {x=obstacle.x-gap,y=obstacle.y-gap,width=obstacle.width+2*gap,height=obstacle.height+2*gap}
        local next_free = {}
        local function add(x,y,width,height)
            if width > 0 and height > 0 then table.insert(next_free,{x=x,y=y,width=width,height=height}) end
        end
        for _, r in ipairs(free) do
            if not overlaps(r,blocked) then table.insert(next_free,r)
            else
                if blocked.x > r.x then add(r.x,r.y,blocked.x-r.x,r.height) end
                if right(blocked) < right(r) then add(right(blocked),r.y,right(r)-right(blocked),r.height) end
                if blocked.y > r.y then add(r.x,r.y,r.width,blocked.y-r.y) end
                if bottom(blocked) < bottom(r) then add(r.x,bottom(blocked),r.width,bottom(r)-bottom(blocked)) end
            end
        end
        free = {}
        for i,r in ipairs(next_free) do
            local redundant = false
            for j,other in ipairs(next_free) do
                if i ~= j and contains(other,r) and (not contains(r,other) or j < i) then redundant=true;break end
            end
            if not redundant then table.insert(free,r) end
        end
    end
    table.sort(free,function(a,b)
        local aa,bb=a.width*a.height,b.width*b.height
        if aa ~= bb then return aa > bb end
        if a.y ~= b.y then return a.y < b.y end
        return a.x < b.x
    end)
    return free
end
function placement.find(area, obstacles, width, height, min_width, min_height, gap)
    for _,r in ipairs(placement.free(area,obstacles,gap)) do
        if r.width >= min_width and r.height >= min_height then
            local w,h=math.min(width,r.width),math.min(height,r.height)
            return {x=r.x+math.floor((r.width-w)/2),y=r.y+math.floor((r.height-h)/2),width=math.floor(w),height=math.floor(h)}
        end
    end
end
function placement.grid(area, count, gap)
    if count == 0 then return {} end
    -- Three fills the whole area: a main half on the left, two stacked
    -- quarters on the right. Four always uses a symmetric 2x2 grid, regardless
    -- of aspect ratio, resolution or monitor. Leave other counts adaptive.
    if count == 3 then
        local width=math.max(1,math.floor((area.width-gap)/2))
        local height=math.max(1,math.floor((area.height-gap)/2))
        return {
            {x=area.x,y=area.y,width=width,height=area.height},
            {x=area.x+width+gap,y=area.y,width=width,height=height},
            {x=area.x+width+gap,y=area.y+height+gap,width=width,height=height},
        }
    end
    local columns,score=1,math.huge
    if count == 4 then
        columns=2
    else
        for c=1,count do
            local rows=math.ceil(count/c)
            local w=(area.width-gap*(c-1))/c
            local h=(area.height-gap*(rows-1))/rows
            if w > 0 and h > 0 then
                local candidate=math.abs(math.log((w/h)/1.5)) + (c*rows-count)*0.08
                if candidate < score then columns,score=c,candidate end
            end
        end
    end
    local rows=math.ceil(count/columns)
    local width=math.max(1,math.floor((area.width-gap*(columns-1))/columns))
    local height=math.max(1,math.floor((area.height-gap*(rows-1))/rows))
    local result={}
    for i=0,count-1 do
        table.insert(result,{x=area.x+(i%columns)*(width+gap),y=area.y+math.floor(i/columns)*(height+gap),width=width,height=height})
    end
    return result
end
return placement
