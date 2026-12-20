local config = require("config.variable")
local geometry = require("config.window_geometry")

if hl.plugin and hl.plugin.hyprbars then
	-- PLUGINS
	hl.config({
		--  plugin = {
		--    hyprbars = {
		--        bar_color = "rgba(42455cdd)",
		--
		--        ["col.text"] = "rgb(cfb4d1)",
		--
		-- bar_height = 40,
		-- bar_padding = 14,
		-- bar_precedence_over_border = true,
		--
		--        bar_text_size = 16,
		--        bar_text_font = "JetBrainsMonoNerdFont",
		--
		-- bar_buttons_alignment = "left",
		-- bar_button_padding = 10
		--    }
		--  }

		plugin = {
			hyprbars = {
				bar_height = 32,
				bar_text_size = 0,
				bar_text_font = "Maple Mono NF CN",
				bar_button_padding = 9,
				bar_padding = 10,
				bar_part_of_window = true,
				bar_precedence_over_border = true,
				-- macOS: the traffic lights sit at the left, closest to the corner first.
				bar_buttons_alignment = "left",

				bar_color = "rgb(" .. config.hyprbar_color .. ")",
				-- bar_blur = false,
				col = {
					text = "rgb(" .. config.hyprbar_color0 .. ")",
				},
				icon_on_hover = true,
			},
		},
	})

	-- Added in the order they appear from the left edge: close (red), minimize (yellow),
	-- maximize (green), like macOS. The colours come from theme/adapters.py window_buttons.
	hl.plugin.hyprbars.add_button({
		bg_color = "rgb(" .. config.hyprbar_color1 .. ")",
		fg_color = "rgb(" .. config.hyprbar_symbol1 .. ")",
		size = 14,
		icon = "󱎘",
		action = "hyprctl dispatch 'hl.dsp.window.close()'",
	})

	hl.plugin.hyprbars.add_button({
		bg_color = "rgb(" .. config.hyprbar_color3 .. ")",
		fg_color = "rgb(" .. config.hyprbar_symbol3 .. ")",
		size = 14,
		icon = "─",
        action = "quickshell ipc -p ~/.config/quickshell call dock minimizeActive",
	})

	hl.plugin.hyprbars.add_button({
		bg_color = "rgb(" .. config.hyprbar_color2 .. ")",
		fg_color = "rgb(" .. config.hyprbar_symbol2 .. ")",
		size = 14,
		icon = "󰹟",
		action = "hyprctl eval 'require(\"config.window_geometry\").maximize(hl.get_window(\"activewindow\"))'",
	})

	-- Disable bar on Tiled
	geometry.hyprbar_rule({
		match = { float = false },
		["hyprbars:no_bar"] = true,
	})

	-- Change focused Bar Color
	hl.window_rule({
		match = { focus = true },
		-- ["hyprbars:bar_color"] = "rgba(" .. focused_HYPRBAR_COLOR .. "dd)",
		["hyprbars:bar_color"] = "rgb(" .. config.focused_hyprbar_color .. ")",
	})
	-- Show bars in dolphin despite being tiled
	geometry.hyprbar_rule({
		match = {
			class = "^(org.kde.dolphin)$",
		},
		["hyprbars:no_bar"] = false,
	})

	geometry.hyprbar_rule({
		match = {
			title = [[^([Pp]icture[-\s]?[Ii]n[-\s]?[Pp]icture)(.*)$]],
		},
		["hyprbars:no_bar"] = true,
	})

	-- Disable hypr in GTK apps

	geometry.hyprbar_rule({
		match = {
			class = "^(com.vixalien.sticky)$",
		},
		["hyprbars:no_bar"] = true,
	})

	geometry.hyprbar_rule({
		match = {
			class = "^(com.vixalien.sticky|net.nokyan.Resources|ca.desrt.dconf-editor|io.github.seadve.Kooha|com.github.phase1geo.minder)$",
		},
		["hyprbars:no_bar"] = true,
	})

	geometry.hyprbar_rule({
		match = {
			class = "^(org.gnome.*)$",
		},
		["hyprbars:no_bar"] = true,
	})

	geometry.hyprbar_rule({
		match = {
			class = "^(ticktick|jetbrains-studio|discord|dev.zed.Zed|blueberry.py|mpv|md.obsidian.Obsidian|zennotes|Xmind|code|com[.]microsoft[.]VSCode|com[.]anthropic[.]Claude|claude-desktop|it.mijorus.smile|zen|firefox|codex-desktop|org[.]ladybird[.]Ladybird)$",
		},
		["hyprbars:no_bar"] = true,
	})

	geometry.hyprbar_rule({
		match = {
			class = "^(Opera GX|vivaldi-stable|google-chrome|brave-origin)$",
		},
		["hyprbars:no_bar"] = true,
	})
    -- Settings has its own draggable header and resize handles.
    geometry.hyprbar_rule({
        match={class="^(org[.]quickshell|quickshell)$",title="^Quickshell Settings$"},
        ["hyprbars:no_bar"]=true,
    })

end
