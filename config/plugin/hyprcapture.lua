if hl.plugin and hl.plugin.hyprcapture then
	-- Described like the binds of config/keybind.lua, so the shortcut guide lists them.
	local capture = "05 Capturas y herramientas | "
	hl.bind("Print", hl.plugin.hyprcapture.open, { description = capture .. "Abrir HyprCapture" })

	-- Can't save the screnshots only to clipboard yet
	-- hl.bind("CTRL + ALT + A", hl.plugin.hyprcapture.open)
	-- hl.bind("CTRL + ALT + A", function()
	-- 	hl.plugin.hyprcapture.quick()
	-- end)

	hl.bind("SUPER + CTRL + A", hl.plugin.hyprcapture.open_editor, { description = capture .. "Abrir el editor de HyprCapture" })
	-- hl.bind("SUPER + CTRL + A", hl.plugin.hyprcapture.cancel)

	hl.config({
		plugin = {
			hyprcapture = {
				save_dir = "~/Pictures/Screenshots/",
			},
		},
	})
end
