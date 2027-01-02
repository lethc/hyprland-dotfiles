local config = require("config.variable")
local palette = require("config.theme")
local desktop_style = require("config.desktop_style")
local keyboard = require("config.keyboard").current()
local light_theme = palette.mode == "light"

hl.config({
    debug = {
        -- Repaint a changed output as a whole: partial damage leaves stale
        -- popup/layer rectangles with this GPU/compositor combination.
        -- Mode 1 still skips unchanged outputs; mode 0 would redraw constantly.
        damage_tracking = 1,
    },
	general = {
		gaps_in = 0,
		gaps_out = 0,
		-- gaps_in=8
		-- gaps_out=15
		border_size = 1,

		-- Dark theme
		col = {
			active_border = {
				colors = {
					"rgba(" .. config.color1 .. "FF)",
				},
				-- For gradient colours
				-- colors = {
				--     "rgba(" .. COLOR1 .. "ee)", "rgba(" .. COLOR2 .. "ee)"
				-- },
				-- angle = 45
			},
			inactive_border = {
				colors = {
					"rgba(" .. config.color2 .. "FF)",
				},
			},
			nogroup_border = {
				colors = {
					"rgba(" .. config.color3 .. "19)",
				},
			},
		},
		resize_on_border = true,
		hover_icon_on_border = false,
		no_focus_fallback = true, -- ?
		layout = "scrolling",
		-- layout = "dwindle",
		-- Snap Configuration for floating windows
		snap = {
			enabled = true,
			window_gap = 10,
			monitor_gap = 10,
			border_overlap = false,
			respect_gaps = false,
		},
	},
	input = {
		kb_layout = keyboard.layout,
		kb_variant = keyboard.variant,
		kb_model = "",
		-- Not grp:alt_shift_toggle: with Alt held, Shift then changes the layout instead of
		-- being Shift, and ALT + SHIFT shortcuts (going back in Alt+Tab) never match.
		kb_options = "",
		kb_rules = "",
		follow_mouse = 2, -- default 1
		focus_on_close = 1,
		float_switch_override_focus = 0,
		mouse_refocus = false,
		-- infamous xset r rate 200 35; ?
		-- repeat_rate = 35,
		-- repeat_delay = 200,

		touchpad = {
			natural_scroll = true,
			disable_while_typing = true,
			scroll_factor = 1,
			tap_and_drag = true,
		},
	},
	cursor = {
		-- Not keep the cursor in the center of the screen
		no_warps = true,
		default_monitor = config.external_monitor,
	},
	gestures = {
		workspace_swipe_use_r = false, -- Existing workspaces on this monitor (m prefix).
		workspace_swipe_distance = 300,
		workspace_swipe_cancel_ratio = 0.35,
		workspace_swipe_min_speed_to_force = 30,
		workspace_swipe_create_new = false,
		workspace_swipe_forever = false,
		workspace_swipe_invert = true,
		workspace_swipe_direction_lock = true,
	},
	decoration = {
		rounding = desktop_style.rounding(12),
		rounding_power = 2,
		dim_inactive = false, -- Dim Inactive
		dim_strength = 0.3,
		dim_special = 0.2,
		dim_around = 0.4,

		-- Tiled windows keep the
		-- existing no_shadow rule. Neutral black avoids colored/light halos.
		shadow = {
			enabled = true,
			range = light_theme and 22 or 28,
			render_power = 3,
			sharp = false,
			offset = { 0, 6 },
			color = light_theme and "rgba(00000033)" or "rgba(00000066)",
			color_inactive = light_theme and "rgba(0000001f)" or "rgba(00000033)",
			scale = 1.0,
		},

		blur = {
			enabled = true,
			-- Light enough for the wallpaper to show through the glass panels.
			size = 4,
			passes = 3,
			new_optimizations = false,
			noise = 0,
			popups = true,
			-- Keep translucent menu shadows from blurring their backdrop in both modes.
			-- The shadow peaks below 0.3 alpha; the menu body stays above 0.4.
			popups_ignorealpha = 0.4,
			ignore_opacity = true,
		},
	},
	group = {
		auto_group = true,
		col = {
			-- border_active = "0xff434343",
			-- border_inactive = "0xff393047",
			-- border_locked_active = "0xffbf9bde",
			-- border_locked_inactive = "0xff514460",
			border_active = "rgba(" .. palette.hex("activeBorder") .. "ff)",
			border_inactive = "rgba(" .. palette.hex("inactiveBorder") .. "ff)",
			border_locked_active = "rgba(" .. palette.hex("purple") .. "ff)",
			border_locked_inactive = "rgba(" .. palette.hex("border") .. "ff)",
		},
		groupbar = {
			enabled = true,
			render_titles = false,
			height = 14,
			indicator_height = 2,
			priority = 3,
			font_size = 10,
			gradients = false,
			text_color = "rgb(" .. palette.hex("text") .. ")",
			scrolling = true,
			col = {
				inactive = "rgb(" .. palette.hex("surface") .. ")",
				active = "rgb(" .. palette.hex("accent") .. ")",
				locked_inactive = "rgb(" .. palette.hex("surface") .. ")",
				locked_active = "rgb(" .. palette.hex("purple") .. ")",
			},
			gaps_in = 1,
			gaps_out = 0,
		},
	},
	binds = {
		allow_workspace_cycles = true,
		drag_threshold = 10, -- Fire a drag event only after dragging for more than 10px
	},
	misc = {
		mouse_move_focuses_monitor = false,
		disable_hyprland_logo = true,
		animate_manual_resizes = true,
		enable_swallow = false,
		focus_on_activate = true,
	},
	dwindle = {
		force_split = 0,
		preserve_split = true,
		smart_split = false,
	},
	master = {
		new_status = "slave",
		new_on_top = true,
		mfact = 0.70,
		orientation = "left",
		smart_resizing = true,
		drop_at_cursor = false,
	},
	scrolling = {
		column_width = 0.9,
	},
	-- XWayland currently looks pixelated on HiDPI screens, due to Xorg’s inability to scale.
	-- https://wiki.hypr.land/Configuring/Advanced-and-Cool/XWayland/#hidpi-xwayland
	xwayland = {
		force_zero_scaling = true,
	},
	ecosystem = {
		no_update_news = true,
	},
})

-- ENVIRONMENT VARIABLES
require("config.env")
-- MONITOR
require("config.monitor")
-- ANIMATIONS
require("config.animation")
-- CHOICES FROM THE QUICKSHELL SETTINGS WINDOW (after the defaults above)
require("config.user_settings").apply()
-- AUTOSTART
require("config.autostart")
-- LAYER RULES
require("config.layer_rule")
-- WINDOW RULES
require("config.window_rule")
-- KEYBINDS
require("config.keybind")
require("config.gestures").setup()
-- WORKSPACES
require("config.workspace")
require("config.window_actions").restore_layouts() -- the ones chosen before a reload
-- PLUGINS
require("config.plugin.bar")
require("config.plugin.hyprcapture")
