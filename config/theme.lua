-- Shared colors are generated separately from Hyprland's behavior/configuration.
local M = {}
local state = os.getenv("XDG_STATE_HOME") or (os.getenv("HOME") .. "/.local/state")
local fallback = {
    background = "#100f1c", surface = "#211e32", surfaceAlt = "#191727",
    selection = "#393047", border = "#514460", activeBorder = "#62566f",
    inactiveBorder = "#393047", text = "#e3e0f0", muted = "#9b91ac",
    accent = "#f26f89", accentHover = "#ff9fb3", onAccent = "#100f1c",
    red = "#f26f89", orange = "#e5a58b", yellow = "#e4bf8b",
    green = "#adc991", cyan = "#8bc9c6", blue = "#9aafe8", purple = "#bf9bde",
}
local ok, colors = pcall(dofile, state .. "/hypr-theme/generated/colors.lua")
M.colors = ok and type(colors) == "table" and colors or fallback
M.mode = M.colors.mode == "light" and "light" or "dark"
function M.hex(role)
    return (M.colors[role] or fallback[role]):gsub("#", "")
end
return M
