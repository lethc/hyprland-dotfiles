local controls = {}

-- Wayland bars do not receive wl_keyboard modifiers without keyboard focus.
-- Key edges provide immediate updates. Poll only during a held Ctrl key, since
-- compositor focus changes can discard a release binding during a cross-window
-- drag. These bindings observe state without consuming application shortcuts.
function controls.setup(ipc)
    local keys = { { symbol = "Control_L", side = "left" }, { symbol = "Control_R", side = "right" } }
    local state = { left = false, right = false }
    local poll
    local function publish(key, pressed, force)
        if force or state[key.side] ~= pressed then
            state[key.side] = pressed
            hl.exec_cmd(ipc .. "controls modifier " .. key.side .. " " .. tostring(pressed))
        end
    end
    local function synchronize(force)
        for _, key in ipairs(keys) do
            publish(key, hl.is_key_down(key.symbol) == true, force)
        end
        poll:set_enabled(state.left or state.right)
    end
    poll = hl.timer(function() synchronize(false) end, { timeout = 40, type = "repeat" })
    poll:set_enabled(false)
    for _, key in ipairs(keys) do
        local function options(release)
            return {
                ignore_mods = true, non_consuming = true, locked = true,
                dont_inhibit = true, release = release,
                description = "quickshell-internal:control-modifier",
            }
        end
        hl.bind(key.symbol, function()
            publish(key, true, false)
            poll:set_enabled(true)
        end, options(false))
        hl.bind(key.symbol, function() synchronize(false) end, options(true))
    end
    synchronize(true)
    return poll
end

return controls
