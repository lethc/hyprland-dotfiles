-- The layout chosen for each workspace, for as long as Hyprland runs: reloading the configuration
-- starts Lua again, and only a file remembers. It is in the folder of this session of Hyprland, so a
-- new session starts with the default everywhere.
local M = {}

-- Only inside Hyprland: `arg` is what the plain interpreter that runs the tests has.
local function session_file()
	local runtime, instance = os.getenv("XDG_RUNTIME_DIR"), os.getenv("HYPRLAND_INSTANCE_SIGNATURE")
	if arg or not runtime or not instance or instance == "" then return nil end
	return runtime .. "/hypr/" .. instance .. "/workspace-layouts"
end

-- { [workspace name] = mode }, from the "mode name" lines that save writes.
function M.load()
	local modes, path = {}, M.path or session_file()
	local file = path and io.open(path, "r")
	if not file then return modes end
	local known = require("config.user_settings").LAYOUTS
	for line in file:lines() do
		local mode, name = line:match("^(%l+) (.+)$")
		if mode and known[mode] then modes[name] = mode end
	end
	file:close()
	return modes
end

function M.save(text)
	local path = M.path or session_file()
	if not path then return end
	-- Whole or not at all: a reload may read it at any moment.
	local file = io.open(path .. ".new", "w")
	if not file then return end
	local written = file:write(text, "\n")
	if file:close() and written then os.rename(path .. ".new", path) end
end

return M
