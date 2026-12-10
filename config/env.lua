-- ENVIRONMENT VARIABLES
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_THEME", "Bibata-Modern-Classic")
hl.env("HYPRCURSOR_SIZE", "24")

hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")
hl.env("WLR_NO_HARDWARE_CURSORS", "1")
hl.env("WINE_VK_VULKAN_ONLY", "1")
hl.env("EDITOR", "nvim")

hl.env("GKT_THEME", "Kanagawa-Yellow-Dark-Dragon")
hl.env("XCURSOR_THEME", "Bloom")
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_THEME", "Bloom")
hl.env("HYPRCURSOR_SIZE", "24")

hl.env("TERMINAL", "foot")
hl.env("EDITOR", "nvim")

-- To use dolphin file-picker in most apps by default
hl.env("GTK_USE_PORTAL", "1")
hl.env("QT_QPA_PLATFORMTHEME", "kde")
-- User-built Qt style: client-side menu shadows on Hyprland.
do
    local data = os.getenv("XDG_DATA_HOME") or (os.getenv("HOME") .. "/.local/share")
    local plugins = data .. "/hypr-theme/qt6/plugins"
    local file = io.open(plugins .. "/styles/libnirvanadarkly.so", "rb")
    if file then
        file:close()
        hl.env("QT_STYLE_OVERRIDE", "NirvanaDarkly")
        local existing = os.getenv("QT_PLUGIN_PATH") or ""
        if not (":" .. existing .. ":"):find(":" .. plugins .. ":", 1, true) then
            hl.env("QT_PLUGIN_PATH", plugins .. (existing ~= "" and ":" .. existing or ""))
        end
    end
end
hl.env("FZF_DEFAULT_OPTS", "--bind alt-j:down,alt-k:up,ctrl-u:preview-up,ctrl-d:preview-down")
hl.env("HYPRSHOT_DIR", "~/Pictures/Screenshots/")
hl.env("_JAVA_OPTIONS", "'-Dawt.useSystemAAFontSettings=gasp'")

-- Force all Apps to use Wayland
hl.env("GDK_BACKEND", "wayland,x11")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
-- hl.env("QT_STYLE_OVERRIDE", "kvantum")
hl.env("MOZ_ENABLE_WAYLAND", "1")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "wayland")
hl.env("OZONE_PLATFORM", "wayland")
hl.env("XDG_SESSION_TYPE", "wayland")

-- fcitx
hl.env("XMODIFIERS", "fcitx5")
hl.env("GTK_IM_MODULE", "fcitx5")
hl.env("QT_IM_MODULE", "fcitx5")

-- Quickshell global menus for GTK 3 (keep GTK_USE_PORTAL for file dialogs).
do
    local base = os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")
    local gtk_session = base .. "/quickshell/config/gtk-global-menu-session.lua"
    local file = io.open(gtk_session, "r")
    if file then file:close(); dofile(gtk_session) end
end

-- GTK 3 title-bar buttons that show their symbols together, like Hyprbar (built
-- by theme/gtk_window_buttons.py). GTK_USE_PORTAL makes GTK ignore the
-- gtk-modules line of settings.ini, so the module goes in the environment.
do
    local data = os.getenv("XDG_DATA_HOME") or (os.getenv("HOME") .. "/.local/share")
    local modules = {}
    -- GTK 3 reads GTK3_MODULES instead of GTK_MODULES: keep what either had.
    for entry in string.gmatch(os.getenv("GTK3_MODULES") or os.getenv("GTK_MODULES") or "", "[^:]+") do
        if not entry:match("gtk3%-window%-buttons%.so$") then modules[#modules + 1] = entry end
    end
    modules[#modules + 1] = data .. "/hypr-theme/gtk3-window-buttons.so"
    -- Open GTK 3 windows follow theme colour changes (colors.css).
    local reload = io.open("/usr/lib/gtk-3.0/modules/libcolorreload-gtk-module.so", "rb")
    if reload then
        reload:close()
        if not table.concat(modules, ":"):find("colorreload-gtk-module", 1, true) then
            modules[#modules + 1] = "colorreload-gtk-module"
        end
    end
    hl.env("GTK3_MODULES", table.concat(modules, ":"))
end

-- Shared Spanish / British English preference, including runtime changes.
require("config.language").apply()
