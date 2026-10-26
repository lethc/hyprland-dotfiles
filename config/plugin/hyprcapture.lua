if hl.plugin and hl.plugin.hyprcapture then
	hl.bind("Print", hl.plugin.hyprcapture.open)

	-- Can't save the screnshots only to clipboard yet
	-- hl.bind("CTRL + ALT + A", hl.plugin.hyprcapture.open)
	-- hl.bind("CTRL + ALT + A", function()
	-- 	hl.plugin.hyprcapture.quick()
	-- end)

	hl.bind("SUPER + CTRL + A", hl.plugin.hyprcapture.open_editor)
	-- hl.bind("SUPER + CTRL + A", hl.plugin.hyprcapture.cancel)

	hl.config({
		plugin = {
			hyprcapture = {
				save_dir = "~/Pictures/Screenshots/",
			},
		},
	})
end
