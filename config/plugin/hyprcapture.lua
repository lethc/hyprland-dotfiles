if hl.plugin and hl.plugin.hyprcapture then
	-- Described like the binds of config/keybind.lua, so the shortcut guide lists them.
	local capture = "05 Capturas y herramientas | "
	hl.bind("Print", hl.plugin.hyprcapture.open, { description = capture .. "Abrir HyprCapture" })

	-- CTRL + ALT + A and SUPER + CTRL + A are the shell's own capturer: see config/keybind.lua.

	hl.config({
		plugin = {
			hyprcapture = {
				save_dir = "~/Pictures/Screenshots/",
			},
		},
	})
end
