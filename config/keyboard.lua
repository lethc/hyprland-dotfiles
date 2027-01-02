-- The keyboard layout of the computer: what the installer of the system (or
-- "localectl set-x11-keymap") left for graphical sessions. Without it, Spanish.
-- Settings → Devices, applied later by config/user_settings.lua, wins over this.
local M = { path = "/etc/X11/xorg.conf.d/00-keyboard.conf" }

function M.read(text)
	local function option(name)
		return text:match('\n%s*Option%s+"' .. name .. '"%s+"([^"]*)"')
	end
	text = "\n" .. (text or "")
	local layout = option("XkbLayout")
	if not layout or layout == "" then
		return { layout = "es", variant = "" }
	end
	return { layout = layout, variant = option("XkbVariant") or "" }
end

function M.current()
	local file = io.open(M.path, "r")
	local text = file and file:read("a")
	if file then
		file:close()
	end
	return M.read(text)
end

return M
