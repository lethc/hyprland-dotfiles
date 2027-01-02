-- lua tests/keyboard.lua (from the root of the repository)
package.path = "./?.lua;" .. package.path
local keyboard = require("config.keyboard")

local function check(text, layout, variant)
	local found = keyboard.read(text)
	assert(found.layout == layout and found.variant == variant, layout .. ": " .. found.layout .. "/" .. found.variant)
end

check(nil, "es", "")
check("", "es", "")
check('# Option "XkbLayout" "us"\n', "es", "")
check('Section "InputClass"\n        Option "XkbLayout" "latam"\nEndSection\n', "latam", "")
check('        Option "XkbLayout" "us"\n        Option "XkbVariant" "intl"\n', "us", "intl")
print("ok")
