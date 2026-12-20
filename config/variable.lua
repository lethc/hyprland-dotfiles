local config = {}

local palette = require("config.theme")
config.color1 = palette.hex("activeBorder")
config.color2 = palette.hex("inactiveBorder")
config.color3 = palette.hex("purple")
config.shadow_color = palette.hex(palette.mode == "light" and "text" or "background")

-- Hyprbar Colors
config.hyprbar_color = palette.hex("surface")
config.focused_hyprbar_color = palette.hex("background")
config.hyprbar_color0 = palette.hex("text")
-- The window buttons come from theme-manager (theme/adapters.py window_buttons), which GTK's
-- title bars use too: vivid in a light theme, dimmed for the Deepin/UOS dark palette. A colors.lua
-- written before that existed still gets the palette's own red, yellow and green (macOS: close, minimize, maximize).
local function button_color(key, role)
    return palette.colors[key] and palette.hex(key) or palette.hex(role)
end
config.hyprbar_color1 = button_color("windowClose", "red")
config.hyprbar_color2 = button_color("windowMaximize", "green")
config.hyprbar_color3 = button_color("windowMinimize", "yellow")
-- Preserve each circle's hue, using only 22% of its RGB intensity for the glyph.
local function dark_symbol(color)
    return (color:gsub("%x%x", function(channel)
        return string.format("%02x", math.floor(tonumber(channel, 16) * 0.22 + 0.5))
    end))
end
config.hyprbar_symbol1 = dark_symbol(config.hyprbar_color1)
config.hyprbar_symbol2 = dark_symbol(config.hyprbar_color2)
config.hyprbar_symbol3 = dark_symbol(config.hyprbar_color3)

-- Hyprland border colors
config.external_monitor = "HDMI-A-1"
config.laptop_monitor = "eDP-1"
config.special_workspace1 = "notes"
config.special_notes_pair = "notes-pair"
config.special_workspace2 = "todos"

-- Workspaces
config.workspace1 = 1
config.workspace2 = 2
config.workspace3 = 3
config.workspace4 = 4
config.workspace5 = 5
config.workspace6 = 6
config.workspace7 = 7
config.workspace8 = 8
config.workspace9 = 9
config.workspace10 = 10

-- Directories
config.dots = "~/.config/hypr/dots/"
config.scripts = config.dots .. ".scripts/"
config.personal_files = "~/Home/Scripts/"
config.hypr_scripts = config.scripts .. "Hyprland/"

-- Keybinds
config.main_mod = "SUPER"
config.alt_mod = "ALT"
config.main_ctrl_mod = "SUPER + CTRL"
config.main_shift_mod = "SUPER + SHIFT"
config.ctrl_alt_mod = "CTRL + ALT"
config.ctrl_shift_mod = "CTRL + SHIFT"

-- Default Applications
config.launcher_theme = "spotlight-dark"
config.terminal = "foot"
config.browser = config.hypr_scripts .. "gtk-browser.sh zen"
config.browser2 = "zen-browser"

return config
