-- LAYER RULES
hl.layer_rule({
	match = { namespace = "vicinae" },
	blur = true,
	ignore_alpha = 0,
})
hl.layer_rule({
	match = { namespace = "gtk-layer-shell" },
	blur = true,
	no_anim = true,
})
hl.layer_rule({
	blur = true,
	match = { namespace = "rofi" },
	ignore_alpha = 0.2,
	no_anim = true,
})
hl.layer_rule({
	match = { namespace = "swaync" },
	blur = true,
})
hl.layer_rule({
	match = { namespace = "swaync-control-center" },
	blur = true,
	no_anim = true,
	ignore_alpha = 0.5,
})
hl.layer_rule({
	match = { namespace = "swaync-notification-window" },
	blur = true,
	no_anim = true,
	ignore_alpha = 0.5,
})
hl.layer_rule({
	match = { namespace = "waybar" },
	blur = true,
    blur_popups = true,
	no_anim = true,
	ignore_alpha = 0.2,
})

hl.layer_rule({
    match = { namespace = "^quickshell(-.*)?$" },
    blur = true,
    blur_popups = true,
    ignore_alpha = 0.2,
    no_anim = true,
})

-- Desktop icons: no compositor blur. With blur + ignore_alpha this full-screen
-- transparent bottom layer leaves a mask behind that keeps hyprbars from
-- painting over the icon edges, so outlines of desktop icons showed through
-- window title bars (most visible on translucent Kitty). The desktop menu has
-- its own namespace and keeps its blur.
hl.layer_rule({
    match = { namespace = "^quickshell-desktop$" },
    blur = false,
})

-- The strips of the bar's fade (under the bar and beside the rounded corners of a
-- full-screen window) are a gradient on the bare wallpaper: blurring any part of
-- them would show as a band where the gradient is still above the general cutoff.
-- The higher order draws them before the desktop, which shares their layer: the
-- icons and the countdown widget are over the fade instead of darkened by it.
hl.layer_rule({
    match = { namespace = "^quickshell-bar-fade$" },
    blur = false,
    order = 1,
})

-- The rings of the clicks in a screen recording: a transparent surface over the whole screen.
hl.layer_rule({
    match = { namespace = "^quickshell-recorder-clicks$" },
    blur = false,
})

-- The frozen screen of a capture and the captures pinned over the windows: pictures, seen as they are.
hl.layer_rule({
    match = { namespace = "^quickshell-screenshot(-pin)?$" },
    blur = false,
})

-- Panels that fade out when they close: the bar (its popups use the bar's
-- rule), Quick Settings, the power menu, the bar control gallery, the strip of workspaces and the level of the
-- volume and the brightness. Hyprland
-- blurs every pixel above ignore_alpha at full strength, so a low cutoff kept a
-- blurred box on screen while the panel faded, and 0 blurred the whole
-- surface, square corners included. Their bodies are at least 0.78 opaque, so
-- 0.5 keeps them blurred at rest and drops the blur as soon as they fade.
hl.layer_rule({
    match = { namespace = "^quickshell-(bar|settings|power|bar-controls|osd|stage)$" },
    blur = true,
    ignore_alpha = 0.5,
})

-- Toggle just the bar's blur at runtime; its popup menus keep their blur.
-- BarMaterialState enables it for the Skyline bar unless it is glass: the fade is
-- drawn without blur, and the styles that keep a blurred bar leave it off.
quickshell_bar_no_blur = hl.layer_rule({
    name = "quickshell-bar-no-blur",
    match = { namespace = "^quickshell-bar$" },
    enabled = false,
    blur = false,
})

-- The glass bar is tinted only 0.24-0.36, below the cutoff above, so it needs a lower
-- one to be blurred at all; BarMaterialState enables this rule only while it is in use.
quickshell_bar_glass = hl.layer_rule({
    name = "quickshell-bar-glass",
    match = { namespace = "^quickshell-bar$" },
    enabled = false,
    ignore_alpha = 0.1,
})

-- noctalia shell
hl.layer_rule({
	name = "noctalia",
	match = {
		namespace = "noctalia-background-.*$",
	},
	ignore_alpha = 0.5,
	blur = true,
	blur_popups = true,
})
