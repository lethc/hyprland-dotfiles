-- Three fingers navigate; four fingers arrange the focused window.
-- Native workspace gestures track the fingers and stay on the focused output.
local geometry = require("config.window_geometry")
local ipc = "quickshell ipc -p ~/.config/quickshell call "

hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })

hl.gesture({
    fingers = 3,
    direction = "up",
    action = function() hl.exec_cmd(ipc .. "launcher windows") end,
})
hl.gesture({
    fingers = 3,
    direction = "down",
    action = function() hl.exec_cmd(ipc .. "launcher toggle") end,
})

-- Reuse Snap's geometry animation and the dock's screenshot animation.
hl.gesture({
    fingers = 4,
    direction = "up",
    action = function()
        local window = hl.get_active_window()
        if window then
            geometry.snap(window, window.monitor, 0, 0, 1, 1)
        end
    end,
})
hl.gesture({
    fingers = 4,
    direction = "down",
    action = function() hl.exec_cmd(ipc .. "dock minimizeActive") end,
})
hl.gesture({
    fingers = 4,
    direction = "pinchin",
    action = function() geometry.center(hl.get_active_window()) end,
})

for _, direction in ipairs({ "left", "right" }) do
    hl.gesture({
        fingers = 3,
        direction = direction,
        mods = "SUPER",
        action = function() hl.dispatch(hl.dsp.focus({ direction = direction })) end,
    })
end
