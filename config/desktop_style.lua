-- Presentation only; user preferences are data, never executable Lua.
local M = {}
local config_home = os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")
local file = io.open(config_home .. "/quickshell/state/appearance.json", "r")
local data = file and file:read("*a") or ""
if file then file:close() end
M.style = data:match('"desktopStyle"%s*:%s*"([a-z0-9]+)"') or "current"
M.kali = M.style == "kali"
-- i3 style: square windows and instant workspace switches, so the
-- workspace tabs drawn by Quickshell feel like i3's tabbed containers.
M.i3 = M.style == "i3"
function M.rounding(legacy)
    if M.i3 then return 0 end
    return M.kali and 6 or legacy
end
return M
