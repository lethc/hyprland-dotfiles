-- Choices made in the Quickshell Settings window. Both files are read as JSON
-- data, never executed: only options listed in hypr-options.json are applied,
-- and only with a value of the declared type and range.
local M = {}

local config_home = os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")
M.schema_path = config_home .. "/quickshell/config/hypr-options.json"
M.state_path = config_home .. "/quickshell/state/hyprland.json"

-- A small JSON decoder for objects, arrays, strings, numbers and literals.
local function decode(text)
    local pos = 1
    local value
    local function skip()
        pos = text:find("[^ \t\r\n]", pos) or #text + 1
    end
    local function fail(what)
        error("invalid JSON (" .. what .. ") at " .. pos, 0)
    end
    local escapes = { b = "\b", f = "\f", n = "\n", r = "\r", t = "\t", ['"'] = '"', ["\\"] = "\\", ["/"] = "/" }
    local function str()
        pos = pos + 1
        local out = {}
        while true do
            local c = text:sub(pos, pos)
            if c == "" then fail("string") end
            if c == '"' then pos = pos + 1; return table.concat(out) end
            if c == "\\" then
                local e = text:sub(pos + 1, pos + 1)
                if e == "u" then
                    local code = tonumber(text:sub(pos + 2, pos + 5), 16)
                    if not code then fail("escape") end
                    out[#out + 1] = utf8.char(code)
                    pos = pos + 6
                elseif escapes[e] then
                    out[#out + 1] = escapes[e]
                    pos = pos + 2
                else
                    fail("escape")
                end
            else
                out[#out + 1] = c
                pos = pos + 1
            end
        end
    end
    function value()
        skip()
        local c = text:sub(pos, pos)
        if c == "{" then
            local obj = {}
            pos = pos + 1
            skip()
            if text:sub(pos, pos) == "}" then pos = pos + 1; return obj end
            while true do
                skip()
                if text:sub(pos, pos) ~= '"' then fail("key") end
                local k = str()
                skip()
                if text:sub(pos, pos) ~= ":" then fail("colon") end
                pos = pos + 1
                obj[k] = value()
                skip()
                local d = text:sub(pos, pos)
                pos = pos + 1
                if d == "}" then return obj end
                if d ~= "," then fail("object") end
            end
        elseif c == "[" then
            local arr = {}
            pos = pos + 1
            skip()
            if text:sub(pos, pos) == "]" then pos = pos + 1; return arr end
            while true do
                arr[#arr + 1] = value()
                skip()
                local d = text:sub(pos, pos)
                pos = pos + 1
                if d == "]" then return arr end
                if d ~= "," then fail("array") end
            end
        elseif c == '"' then
            return str()
        elseif text:sub(pos, pos + 3) == "true" then
            pos = pos + 4; return true
        elseif text:sub(pos, pos + 4) == "false" then
            pos = pos + 5; return false
        elseif text:sub(pos, pos + 3) == "null" then
            pos = pos + 4; return nil
        end
        local num = text:match("^-?%d+%.?%d*[eE]?[-+]?%d*", pos)
        if not num or num == "" or not tonumber(num) then fail("value") end
        pos = pos + #num
        return tonumber(num)
    end
    local result = value()
    skip()
    if pos <= #text then fail("trailing data") end
    return result
end
M.decode = decode

local function read_json(path)
    local file = io.open(path, "r")
    if not file then return nil end
    local text = file:read("*a")
    file:close()
    local ok, data = pcall(decode, text)
    if ok and type(data) == "table" then return data end
    return nil
end

-- Returns the accepted value, or nil when it does not match the option.
function M.validate(option, value)
    local kind = option.type
    if kind == "bool" then
        if type(value) == "boolean" then return value end
        return nil
    elseif kind == "int" or kind == "float" then
        if type(value) ~= "number" or value ~= value then return nil end
        if kind == "int" and math.type(value) ~= "integer" and value % 1 ~= 0 then return nil end
        if value < option.min or value > option.max then return nil end
        return kind == "int" and math.tointeger(value) or value
    elseif kind == "choice" then
        for _, choice in ipairs(option.options or {}) do
            if choice.value == value then return value end
        end
    end
    return nil
end

-- Builds the nested hl.config() table from the saved overrides.
function M.options(schema, state)
    local result, count = {}, 0
    local saved = state and state.options
    if type(saved) ~= "table" then return result, 0 end
    for _, option in ipairs(schema and schema.options or {}) do
        local raw = saved[option.key]
        if raw ~= nil then
            local value = M.validate(option, raw)
            if value ~= nil then
                local node, parts = result, {}
                for part in option.key:gmatch("[^.]+") do parts[#parts + 1] = part end
                for i = 1, #parts - 1 do
                    node[parts[i]] = node[parts[i]] or {}
                    node = node[parts[i]]
                end
                node[parts[#parts]] = value
                count = count + 1
            end
        end
    end
    return result, count
end

local function valid_mode(mode)
    return mode == "preferred" or mode == "highres" or mode == "highrr"
        or (type(mode) == "string" and mode:match("^%d+x%d+@?%d*%.?%d*$") ~= nil)
end

-- Merges saved display choices (mode, scale, rotation) over a monitor spec.
function M.monitor(spec, state)
    state = state or M.state()
    local saved = state and type(state.monitors) == "table" and state.monitors[spec.output]
    if type(saved) ~= "table" then return spec end
    local merged = {}
    for k, v in pairs(spec) do merged[k] = v end
    if valid_mode(saved.mode) then merged.mode = saved.mode end
    if type(saved.scale) == "number" and saved.scale >= 0.5 and saved.scale <= 3 then merged.scale = saved.scale end
    if math.type(saved.transform) == "integer" and saved.transform >= 0 and saved.transform <= 7 then
        merged.transform = saved.transform
    end
    return merged
end

-- The layout of workspaces nobody chose one for ("auto" is floating cascade; "beside" is
-- the same one next to the desktop widgets, see widget_space.lua).
M.LAYOUTS = { auto = true, beside = true, dwindle = true, scrolling = true, master = true, monocle = true }
-- The i3 desktop style tiles: there "auto" means dwindle, so the first
-- window of an empty workspace fills the screen as in i3.
function M.effective_layout(layout)
    local ok, style = pcall(require, "config.desktop_style")
    if layout == "auto" and ok and style.i3 then return "dwindle" end
    return layout
end
function M.default_layout(state)
    state = state or M.state()
    local layout = state and state.workspaceLayout
    return M.effective_layout(M.LAYOUTS[layout] and layout or "auto")
end

-- Which edge of a title bar holds the window buttons: "right" (minimize, maximize,
-- close; the default) or "left" (close, minimize, maximize, like macOS).
function M.window_buttons_side(state)
    -- Read fresh: a config reload must see the choice just made in Settings.
    state = state or read_json(M.state_path)
    return state and state.windowButtonsSide == "left" and "left" or "right"
end

local cached_state
function M.state()
    if cached_state == nil then cached_state = read_json(M.state_path) or false end
    return cached_state or nil
end

function M.apply()
    local options = M.options(read_json(M.schema_path), M.state())
    -- A native default layout is also Hyprland's layout for those workspaces.
    local default = M.default_layout()
    if default ~= "auto" and default ~= "beside" then
        options.general = options.general or {}
        options.general.layout = default
    end
    if next(options) ~= nil then
        local ok, err = pcall(hl.config, options)
        if not ok then print("user_settings: " .. tostring(err)) end
    end
end

return M
