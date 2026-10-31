-- Presentation only; user preferences are data, never executable Lua.
local M = {}
local config_home = os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")
local file = io.open(config_home .. "/quickshell/state/appearance.json", "r")
local data = file and file:read("*a") or ""
if file then file:close() end
M.kali = data:match('"desktopStyle"%s*:%s*"([a-z]+)"') == "kali"
function M.rounding(legacy)
    return M.kali and 6 or legacy
end
return M
