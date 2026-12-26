local config = require("config.variable")
local desktop_style = require("config.desktop_style")
local geometry = require("config.window_geometry")

-- GENERAL
hl.window_rule({
	match = {
		class = "^(.*)$",
	},
	float = true,
    -- Snap handles native maximise requests as Complete floating geometry.
    -- Suppress the compositor default; keyboard maximise remains available.
    -- Keep fullscreen requests enabled for video players and browsers.
    suppress_event = "maximize",
})

-- Preserve protocol-modal dialogs even if the optional native bridge is absent.
hl.window_rule({match={modal=true},float=true,tag="geometry-auxiliary"})

-- Geometry is applied once, after the new window is counted in its workspace.
hl.on("window.open", geometry.on_open)
hl.on("window.close", geometry.on_close)
hl.on("config.reloaded", geometry.remember_existing)
-- And again when its workspace changes monitor.
require("config.window_fit").setup()
require("config.widget_space").setup()

-- Scope the wrapper to this file, including future hl.window_rule calls. The
-- broad float/modal defaults above are not app-specific placement overrides.
-- Other modules and appearance-only rules keep their original behavior.
local hl = setmetatable({window_rule=geometry.window_rule}, {__index=hl})

hl.window_rule({
	match = {
		workspace = "L:extraOne",
	},
    float = false,
	rounding = desktop_style.rounding(20),
})
-- Change the border color of semi-fullscreen windows
hl.window_rule({
	match = {
		fullscreen = true,
	},
	border_color = "rgb(FF0000) rgb(880808)",
})
-- Workspaces modifications
hl.window_rule({
	match = {
		workspace = "special:notes",
	},
	rounding = desktop_style.rounding(20),
})
-- Float all windows in workspace 4
-- hl.window_rule({
-- 	match = {
--         workspace = "4",
-- 	},
--     float = true,
-- })

-- Prevent idle state in fullscreen windows like video players (Youtube, etc)
hl.window_rule({
	match = {
		class = "^(.*)$",
	},
	idle_inhibit = "fullscreen",
})
hl.window_rule({
	match = {
		class = "^(zen)$",
		title = "^(.*YouTube.*)$",
	},
	idle_inhibit = "focus",
})
hl.window_rule({
	match = {
		-- Any application whose window class ends with exe. This primarily targets Wine or Proton games and Windows applications running on Linux
		class = "^(mpv|.+exe|celluloid)$",
	},
	idle_inhibit = "focus",
})
hl.window_rule({
	name = "idle-inhibit-music",
	match = { class = ".*Lollypop.*" },
	idle_inhibit = "focus",
})
hl.window_rule({
	-- name = "apply-something",
	-- border_size = 10,
	match = {
		class = "(Alacritty|kitty|foot)",
	},
	scroll_touchpad = 1.5,
	scroll_mouse = 3.0,
})
-- The terminal supplies background transparency; Hyprland blurs only what is behind it.
hl.window_rule({
    name = "terminal-background-blur",
    match = { class = "^(foot|kitty)$" },
    no_blur = false,
})
-- Fix Jetbrain IDEs focus/rerendering problem
-- hl.window_rule({
-- 	match = {
-- 		class = "^jetbrains-.*$",
-- 		float = true,
-- 		title = [[^$|^\s$|^win\d+$]],
-- 	},
-- 	no_initial_focus = true,
-- })
-- Zathura
hl.window_rule({
	match = {
		class = "^(org.pwmt.zathura)$",
	},
	opacity = "0.80 0.70",
})
-- FLOATING WINDOWS

-- size (width) (height)
-- move from (0.00, right -> 0.90, left) (0.00 down -> 0.90 top)
-- BIGGER WINDOWS
-- windowrule = match:title ^(Zen Browser.*|.*Mozilla Firefox)$, \
--                 size (monitor_w*0.9) (monitor_h*0.9), \
--                 move (monitor_w-window_w-(monitor_w*0.05)) (monitor_h-window_h-(monitor_h*0.03))

-- Floating by Title
hl.window_rule({
	match = {
		title = "^(Float|Float 2|Fella|todo|countdown)$",
	},
	float = true,
	animation = "popin",
	size = { "(monitor_w*0.6)", "(monitor_h*0.6)" },
	move = { "(monitor_w*0.20)", "(monitor_h*0.18)" },
})
hl.window_rule({
	match = {
		title = "^(Meeting Chat|fzf|ZenNotes Quick Capture)$",
	},
	float = true,
})

hl.window_rule({
	match = {
		title = "^(64Gram)$",
	},
	float = true,
	pin = true,
})
-- MEGA's window is always 402x564. Asked for another size (a share of the screen), it grew from
-- its centre after being placed, over the bar and off the top of a small screen. So: its own size,
-- and pixels from the top right corner. 69 is the bar (24), a gap (12), the title bar (32) and
-- the border (1); 415 is its width, the gap and the border.
hl.window_rule({
	match = {
		title = "^(MEGAsync)$",
	},
	float = true,
	size = { 402, 564 },
	move = { "(monitor_w-415)", 69 },
})
hl.window_rule({
	match = {
		title = [[^([Pp]icture[-\s]?[Ii]n[-\s]?[Pp]icture)(.*)$]],
	},
	float = true,
	pin = true,
	no_dim = true,
	suppress_event = "activatefocus",
	no_initial_focus = true,
	size = { "(monitor_w*0.30)", "(monitor_h*0.30)" },
	move = { "(monitor_w*0.69)", "(monitor_h*0.65)" },
})
-- hl.window_rule({ -- Also affects some dolphin pop-ups, inconvenient
-- 	match = {
-- 		title = [[^(Open.*File?|Save.*Files?|All Files|Save|File Upload|Library|Open Folder|Choose wallpaper|Choose Files|Select files|Preview|Pick a Font)(.*)$]],
-- 	},
-- 	float = true,
-- 	size = { "(monitor_w*0.6)", "(monitor_h*0.6)" },
-- 	move = { "(monitor_w*0.20)", "(monitor_h*0.15)" },
-- })

-- Floating by Class
-- Image viewers (Loupe, Gwenview) are not listed: a float rule counts as an
-- explicit placement, which stopped window_geometry from fitting them to the
-- screen. It floats them itself, at most 80% of the usable area, centred.
hl.window_rule({
	match = {
		class = "^(hyprland-share-picker|org.kde.kdeconnect.daemon|nl.hjdskes.gcolor3|Waydroid|waydroid.com.metrolist.music|org.kde.keditfiletype|org.kde.polkit-kde-authentication-agent-1|org.inkscape.Inkscape)$",
	},
	float = true,
})
hl.window_rule({
	match = {
		class = "^(clipse-gui)$",
	},
	float = true,
	no_dim = true,
	animation = "popin",
	size = { "(monitor_w*0.3)", "(monitor_h*0.6)" },
	move = { "(monitor_w*0.35)", "(monitor_h*0.18)" },
})
-- sticky notes
hl.window_rule({
	match = {
		class = "^(com.vixalien.sticky)$"
	},
	float = true,
	no_dim = true,
	animation = "popin",
	pin = true,
    no_initial_focus = true,
	size = { "(monitor_w*0.2)", "(monitor_h*0.2)" },
	move = { "(monitor_w*0.75)", "(monitor_h*0.10)" },
	workspace = "K:extra",
})
-- hl.window_rule({ match = { class = "com.vixalien.sticky", title = "Notas adhesivas|Sticky Notes" },  float = false })
hl.window_rule({ match = { class = "com.vixalien.sticky", title = "Notas adhesivas" },  float = false })
hl.window_rule({
	match = {
		class = "^(org.pulseaudio.pavucontrol|pavucontrol-qt|nvim-wl-anywhere|deepin-editor|editor)$",
	},
	float = true,
	animation = "popin",
	size = { "(monitor_w*0.6)", "(monitor_h*0.6)" },
	move = { "(monitor_w*0.20)", "(monitor_h*0.15)" },
})
hl.window_rule({
	match = {
		class = "^(nm-connection-editor|it.mijorus.smile)$",
	},
	float = true,
	animation = "popin",
	size = { "(monitor_w*0.3)", "(monitor_h*0.3)" },
	move = { "(monitor_w*0.30)", "(monitor_h*0.30)" },
})
hl.window_rule({
	match = {
		class = "^google-chrome.$",
	},
	float = true,
	pin = true,
	no_dim = true,
	suppress_event = "activatefocus",
	no_initial_focus = true,
	animation = "popin",
	move = { "(monitor_w*0.69)", "(monitor_h*0.65)" },
})

-- DEFAULT WORKSPACE

-- Workspace by Title
-- hl.window_rule({
-- 	match = {
-- 		title = "^(?!.*(gtt|Float)).*$",
-- 	},
-- 	workspace = config.workspace3,
-- })
hl.window_rule({
	match = {
		title = "^(Video|Music)$",
	},
	workspace = config.workspace6,
})

-- Workspace by Class
-- hl.window_rule({
-- 	match = {
-- 		class = "^(ticktick)$",
-- 	},
-- 	workspace = "K:extra",
--     no_initial_focus = true,
-- })
-- hl.window_rule({
-- 	match = {
-- 		class = "^(mpv)$",
-- 	},
-- 	workspace = config.workspace2,
-- })
hl.window_rule({
	match = {
		class = "^(sioyek|calibre-gui)$",
	},
	workspace = config.workspace5,
})
hl.window_rule({
	match = {
		-- class = "^(io.bassi.Amberol|vlc|FreeTube|Waydroid|waydroid.com.metrolist.music|zoom|krita|org.inkscape.Inkscape|org.kde.kdenlive)$",
		class = "^(io.bassi.Amberol|vlc|FreeTube|Waydroid|waydroid.com.metrolist.music|zoom|krita|org.kde.kdenlive)$",
	},
	workspace = config.workspace6,
})
hl.window_rule({
	match = {
		class = "^(qt6ct|qt5ct|net.nokyan.Resources|org.gnome.Solanum)$",
	},
	workspace = config.workspace7,
})
hl.window_rule({
	match = {
		class = "^(Mailspring)$",
	},
	workspace = config.workspace8,
})
-- hl.window_rule({
-- 	match = {
-- 		class = "^(org.telegram.desktop)$",
-- 	},
-- 	workspace = config.workspace9,
-- })

-- Apply after workspace/app appearance rules: every native tiled layout has
-- square corners, while floating windows/dialogs retain their normal rounding.
hl.window_rule({
    name = "square-tiled-windows",
    match = { float = false },
    rounding = 0,
    no_shadow = true,
})

-- Snap corners override appearance-only app rules only while its tag is active.
geometry.install_snap_rule()

-- The settings app is an independent floating window in every workspace layout.
-- Its explicit placement excludes it from automatic cascade/reflow policies.
hl.window_rule({
    name="quickshell-settings-window",
    match={class="^(org[.]quickshell|quickshell)$",title="^Quickshell Settings$"},
    float=true,
    center=true,
})
