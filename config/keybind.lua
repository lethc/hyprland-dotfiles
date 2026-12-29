local config = require("config.variable")
local geometry = require("config.window_geometry")
local window_actions = require("config.window_actions")
local window_fit = require("config.window_fit")

-- Descriptions are also the live source for Quickshell's shortcut guide.
-- Keep category numbers for a stable order in the guide, not alphabetical order.
local registered = {}
local function bind(category, keys, description, dispatcher, options)
	assert(not registered[keys], "Duplicate shortcut: " .. keys)
	registered[keys] = true
	options = options or {}
	options.description = category .. " | " .. description
	hl.bind(keys, dispatcher, options)
end
local function run(category, keys, description, command, options)
	bind(category, keys, description, hl.dsp.exec_cmd(command), options)
end
-- Apps: in the i3 style they open in the next free workspace.
local launch_workspace = require("config.launch_workspace")
local function app(category, keys, description, command)
	bind(category, keys, description, function() launch_workspace.exec(command) end)
end
local super, shift, ctrl = config.main_mod, config.main_shift_mod, config.main_ctrl_mod
local ipc = "quickshell ipc -p ~/.config/quickshell call "

local apps = "01 Aplicaciones y búsqueda"
app(apps, super .. " + RETURN", "Abrir terminal", config.terminal)
app(apps, "CTRL + ALT + T", "Abrir terminal (alternativa)", config.terminal)
run(apps, "ALT + RETURN", "Abrir terminal flotante", config.terminal .. " --title=Float")
-- Replaces gtt: the search translator falls back to other services instead of stalling.
run(apps, shift .. " + RETURN", "Abrir el traductor", ipc .. "search open translate")
run(apps, super .. " + SPACE", "Búsqueda universal", ipc .. "launcher toggle")
app(apps, super .. " + E", "Abrir explorador de archivos", "dolphin")
app(apps, shift .. " + E", "Abrir Yazi", config.terminal .. " -e yazi")
-- run(apps, super .. " + B", "Abrir navegador", config.browser)
run(apps, super .. " + V", "Buscar en el portapapeles", ipc .. "search open clipboard")
run(apps, shift .. " + V", "Portapapeles: solo fijados", ipc .. "search open pinned")
run(apps, super .. " + D", "Buscar el significado de una palabra", ipc .. "search open dictionary")
run(apps, super .. " + period", "Elegir emoji", ipc .. "search open emoji")
app(apps, "XF86Calculator", "Abrir calculadora", "qalculate-gtk")
run(apps, shift .. " + I", "Abrir monitor del sistema", config.terminal .. " --title=Float -e btop")
run(apps, super .. " + I", "Abrir sesiones", ipc .. "search open herdr")
run(apps, super .. " + S", "Buscar en la web", ipc .. "search open web")
run(apps, super .. " + B", "Buscar marcadores", ipc .. "search open bookmarks")
local notes_pair = require("config.notes_pair")
bind(apps, super .. " + C", "Abrir notas con Obsidian", function() notes_pair.open("television") end)
bind(apps, shift .. " + C", "Buscar contenido de notas con Obsidian", function() notes_pair.open("search") end)
run(apps, super .. " + code:61", "Buscar pestañas de Zen", config.personal_files .. "Rofi/zen_tabs.sh")
run(
	apps,
	shift .. " + code:61",
	"Automatizar prompt de pestaña",
	config.personal_files .. "Rofi/tabs_prompt_automation.sh"
)
run(apps, "SUPER + ALT + P", "Abrir lugares", ipc .. "search open places")
run(apps, "SUPER + ALT + T", "Nueva tarea (TickTick)", ipc .. "ticktick toggle")

local windows = "02 Ventanas y dock"
bind(windows, super .. " + Q", "Cerrar ventana (Quit)", hl.dsp.window.close())
bind(windows, "ALT + F4", "Cerrar ventana (alternativa)", hl.dsp.window.close())
run(windows, shift .. " + M", "Minimizar en el dock (Minimize)", ipc .. "dock minimizeActive")
bind(windows, super .. " + F", "Alternar flotante (80% centrado si es la única ventana)", function()
	geometry.toggle_float(hl.get_active_window())
end)
bind(
	windows,
	shift .. " + F",
	"Alternar pantalla completa",
	hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" })
)
bind(
	windows,
	ctrl .. " + F",
	"Alternar maximizada",
	function() geometry.toggle_maximized(hl.get_active_window()) end
)
bind(windows, super .. " + M", "Snap Completa: ocupar el área útil como ventana flotante", function()
	local window = hl.get_active_window()
	if window then
		geometry.snap(window, window.monitor, 0, 0, 1, 1)
	end
end)
bind(windows, ctrl .. " + C", "Centrar ventana al 80% (Center)", function()
	geometry.center(hl.get_active_window())
end)
bind(windows, "SUPER + CTRL + SHIFT + F", "Alternar todas las ventanas del espacio: flotantes / mosaico", function()
	window_actions.toggle_floating_all()
end)
run(windows, "SUPER + ALT + SPACE", "Elegir layout del espacio (recientes)", config.scripts .. "quickshell/layout_picker")
bind(windows, ctrl .. " + L", "Alternar layout del espacio: scrolling / dwindle", function()
	window_actions.toggle_layout()
end)
bind(windows, super .. " + P", "Fijar ventana en todos los espacios (Pin)", hl.dsp.window.pin())
run(windows, super .. " + TAB", "Buscar entre ventanas abiertas", ipc .. "launcher windows")
-- Tag each Alt-held session so release/open IPC messages can arrive out of order.
local switch_session, switch_serial, switch_restore = nil, 0, false
local switch_epoch = string.format("%d-%.0f", os.time(), os.clock() * 1000000)
local function app_step(direction, window_mode)
    if not switch_session then
        switch_restore = false
        switch_serial = switch_serial + 1
        switch_session = switch_epoch .. "-" .. switch_serial
    end
    hl.exec_cmd(ipc .. (window_mode and "apps windows " or "apps step ") .. switch_session .. " " .. direction)
end
bind(windows, "ALT + TAB", "Selector de aplicaciones", function() app_step(1) end)
bind(windows, "ALT + SHIFT + TAB", "Selector de aplicaciones (anterior)", function() app_step(-1) end)
-- Avoid browser Alt-letter shortcuts for same-application windows.
bind(windows, "CTRL + ALT + TAB", "Ventanas de la aplicación activa", function() app_step(1, true) end)
bind(windows, "CTRL + ALT + SHIFT + TAB", "Ventanas de la aplicación activa (anterior)", function() app_step(-1, true) end)
-- Modifier-only release binds are suppressed after a chord. Observe the key
-- release itself (XKB codes include the evdev +8 offset), even for quick taps.
hl.on("input.keyboard.key", function(key, timestamp, state)
    if not switch_session then return end
    if state == 1 and (key == 133 or key == 134) then switch_restore = true end
    if state == 0 and (key == 64 or key == 108) then
        hl.exec_cmd(ipc .. "apps release " .. switch_session .. " " .. tostring(switch_restore))
        switch_session = nil
    end
end)

run(windows, "SUPER + ALT + TAB", "Última ventana del monitor", config.hypr_scripts .. "switchLastWindow lastmonitor")
bind(
	windows,
	super .. " + mouse:272",
	"Mover ventana: Super + arrastrar con botón izquierdo",
	hl.dsp.window.drag(),
	{ mouse = true }
)
bind(
	windows,
	super .. " + mouse:273",
	"Redimensionar: Super + arrastrar con botón derecho",
	hl.dsp.window.resize(),
	{ mouse = true }
)
bind(
	windows,
	ctrl .. " + mouse:272",
	"Redimensionar: Super + Ctrl + arrastrar",
	hl.dsp.window.resize(),
	{ mouse = true }
)
-- Directional dispatchers follow the active layout (dwindle/master/scrolling/etc.).
-- Keep arrows as aliases; H/J/K/L mirror Vim's left/down/up/right motions.
for _, motion in ipairs({ { "left", "H" }, { "down", "J" }, { "up", "K" }, { "right", "L" } }) do
	local direction = motion[1]
	local names = { left = "izquierda", right = "derecha", up = "arriba", down = "abajo" }
	for _, key in ipairs(motion) do
		bind(
			windows,
			super .. " + " .. key,
			"Enfocar ventana hacia " .. names[direction],
			function() window_actions.focus_direction(direction) end
		)
		bind(
			windows,
			shift .. " + " .. key,
			"Intercambiar ventana hacia " .. names[direction],
			hl.dsp.window.swap({ direction = direction })
		)
	end
end

local spaces = "03 Espacios de trabajo"
-- Keep the previous script behavior, including switching back on a second press.
local workspace_names = { "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten" }
for i, name in ipairs(workspace_names) do
	local key = tostring(i % 10)
	run(
		spaces,
		super .. " + " .. key,
		"Ir al espacio " .. i .. " (auto_switch_workspace " .. name .. ")",
		config.hypr_scripts .. "auto_switch_workspace " .. name
	)
	bind(
		spaces,
		shift .. " + " .. key,
		"Mover ventana al espacio " .. i,
		function() window_fit.send(i) end
	)
end
for i, name in ipairs(require("config.workspace_homes").extras) do
	bind(spaces, "SUPER + ALT + " .. i, "Ir al espacio " .. name, hl.dsp.focus({ workspace = "name:" .. name }))
	bind(
		spaces,
		"SUPER + ALT + SHIFT + " .. i,
		"Mover ventana a " .. name,
		function() window_fit.send("name:" .. name) end
	)
end
for _, spec in ipairs({ { "N", config.special_workspace1, "Notas" }, { "T", config.special_workspace2, "Tareas" } }) do
	bind(spaces, super .. " + " .. spec[1], "Mostrar u ocultar " .. spec[3], hl.dsp.workspace.toggle_special(spec[2]))
	bind(
		spaces,
		shift .. " + " .. spec[1],
		"Mover ventana a " .. spec[3],
		function() window_fit.send("special:" .. spec[2]) end
	)
end
-- bind(spaces, "SUPER + CTRL + left", "Espacio anterior", hl.dsp.focus({ workspace = "r-1" }))
-- bind(spaces, "SUPER + CTRL + right", "Espacio siguiente", hl.dsp.focus({ workspace = "r+1" }))
-- bind(spaces, super .. " + mouse_up", "Espacio anterior con la rueda", hl.dsp.focus({ workspace = "r-1" }))
-- bind(spaces, super .. " + mouse_down", "Espacio siguiente con la rueda", hl.dsp.focus({ workspace = "r+1" }))
run(spaces, "SUPER + CTRL + left", "Espacio anterior", config.hypr_scripts .. "switchActiveWorkspace down")
run(spaces, "SUPER + CTRL + right", "Espacio siguiente", config.hypr_scripts .. "switchActiveWorkspace up")
run(spaces, "SUPER + mouse_up", "Espacio siguiente con la rueda", config.hypr_scripts .. "switchActiveWorkspace up pointer")
run(spaces, "SUPER + mouse_down", "Espacio anterior con la rueda", config.hypr_scripts .. "switchActiveWorkspace down pointer")
run(spaces, "SUPER + CTRL + K", "Espacio siguiente con la rueda", config.hypr_scripts .. "switchActiveWorkspace up pointer")
run(spaces, "SUPER + CTRL + J", "Espacio anterior con la rueda", config.hypr_scripts .. "switchActiveWorkspace down pointer")
bind(
	spaces,
	ctrl .. " + T",
	"Intercambiar espacios entre monitores",
	hl.dsp.workspace.swap_monitors({ monitor1 = "current", monitor2 = "-1" })
)

local groups = "04 Grupos de ventanas"
bind(groups, super .. " + G", "Crear o deshacer grupo (Group)", hl.dsp.group.toggle())
bind(groups, ctrl .. " + TAB", "Siguiente ventana del grupo", hl.dsp.group.next())
bind(groups, "SUPER + CTRL + SHIFT + TAB", "Ventana anterior del grupo", hl.dsp.group.prev())
bind(groups, shift .. " + G", "Bloquear o desbloquear grupo", hl.dsp.group.lock())

local capture = "05 Capturas y herramientas"
-- Print belongs to HyprCapture while the plugin is loaded (config/plugin/hyprcapture.lua): two binds on one
-- key both run. The region capture keeps CTRL + ALT + A.
if not (hl.plugin and hl.plugin.hyprcapture) then
	run(capture, "Print", "Capturar región al portapapeles", config.scripts .. "utils/screenshot screenshot")
end
run(capture, "SHIFT + Print", "Guardar captura de región", config.scripts .. "utils/screenshot saveScreenshot")
run(
	capture,
	"CTRL + ALT + A",
	"Capturar región al portapapeles (alternativa)",
	config.scripts .. "utils/screenshot screenshot"
)
run(
	capture,
	"SUPER + SHIFT + A",
	"Capturar toda la pantalla",
	config.scripts .. "utils/screenshot fullScreenshot"
)
-- run(
-- 	capture,
-- 	"SUPER + CTRL + A",
-- 	"Guardar captura de región (alternativa)",
-- 	config.scripts .. "utils/screenshot saveScreenshot"
-- )
run(
	capture,
	"CTRL + ALT + S",
	"Reconocer texto en una captura (OCR)",
	config.scripts .. "utils/screenshot ocrScreenshot"
)
run(
	capture,
	"CTRL + ALT + D",
	"Reconocer texto en español (OCR)",
	config.scripts .. "utils/screenshot esOcrScreenshot"
)
run(
	capture,
	"CTRL + ALT + I",
	"Reconocer texto en coreano (OCR)",
	config.scripts .. "utils/screenshot korOcrScreenshot"
)
run(capture, shift .. " + R", "Grabar pantalla o detener la grabación", ipc .. "screen-recorder record")
run(capture, shift .. " + X", "Elegir color de la pantalla", config.scripts .. "utils/colorpicker")
run(
	capture,
	"ALT + U",
	"Llevar cursor a la esquina",
	"hyprctl eval 'hl.dispatch(hl.dsp.cursor.move_to_corner({corner=2}))'"
)

local media = "06 Audio y brillo"
-- The bar changes the volume, in steps of its own scale; without the bar, wpctl does.
local function volume(direction, fallback)
	return ipc .. "volume step " .. direction .. " | grep -q true || wpctl set-volume @DEFAULT_AUDIO_SINK@ " .. fallback
end
run(media, "XF86AudioRaiseVolume", "Subir volumen", volume(1, "5%+"), { repeating = true })
run(media, "XF86AudioLowerVolume", "Bajar volumen", volume(-1, "5%-"), { repeating = true })
run(
	media,
	"XF86AudioMute",
	"Silenciar o activar audio",
	ipc .. "volume mute | grep -q true || wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle",
	{ locked = true }
)
run(media, super .. " + F9", "Bajar volumen (alternativa)", volume(-1, "5%-"))
run(media, super .. " + F10", "Subir volumen (alternativa)", volume(1, "5%+"))
run(media, "XF86AudioPlay", "Reproducir o pausar", "playerctl play-pause", { locked = true })
run(media, "XF86AudioPrev", "Pista anterior", "playerctl previous", { locked = true })
run(media, "XF86AudioNext", "Pista siguiente", "playerctl next", { locked = true })
run(media, "XF86MonBrightnessUp", "Subir brillo", config.scripts .. "utils/brightness up", { repeating = true })
run(media, "XF86MonBrightnessDown", "Bajar brillo", config.scripts .. "utils/brightness down", { repeating = true })

local system = "07 Sistema, apariencia y ayuda"
-- Also leave editing when only the bar is active; preserve Escape for apps.
run(system, "Escape", "Terminar edición de controles", ipc .. "controls finishEditing", { non_consuming = true })
run(system, "CTRL + ALT + Delete", "Abrir opciones de sesión y energía", ipc .. "power toggle")
run(system, "SUPER + ALT + L", "Bloquear sesión (Lock)",
	"pidof hyprlock || python3 ~/.config/hypr/lock/lock.py || hyprlock")
run(system, "SUPER + CTRL + SPACE", "Abrir ajustes rápidos", ipc .. "settings toggle")
run(system, super .. " + F1", "Mostrar todos los atajos de Hyprland", ipc .. "shortcuts toggle")
run(system, shift .. " + B", "Reiniciar Quickshell de forma segura", config.hypr_scripts .. "restartBar quickshell")
run(system, shift .. " + O", "Editar configuraciones", ipc .. "search open config")
run(system, ctrl .. " + E", "Mostrar u ocultar la tira de espacios", ipc .. "stage toggle")
run(system, ctrl .. " + P", "Elegir fondo de pantalla", ipc .. "wallpaper toggle")
run(system, super .. " + Z", "Aplicar fondo aleatorio", "python3 ~/.config/hypr/dots/quickshell/scripts/wallpaper-picker.py random")
run(system, "SUPER + ALT + C", "Mostrar fecha y hora", config.scripts .. "utils/notifySend date")
run(system, "SUPER + ALT + B", "Mostrar estado de batería", config.scripts .. "utils/notifySend battery")
