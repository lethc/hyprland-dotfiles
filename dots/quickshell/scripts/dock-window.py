"""Move explicitly selected Hyprland windows to/from the dock's scratchpad.

No focus-based dispatcher is used for a window action. Requests arrive as JSON
on stdin; every move checks both the address and process identity.
"""
import json
import math
import re
import subprocess
import sys
import time

PARKING_WORKSPACE = "special:quickshell-dock"


def hypr(*args):
    result = subprocess.run(["hyprctl", *args], capture_output=True, text=True,
                            timeout=5, check=True)
    return result.stdout.strip()


def query(name):
    return json.loads(hypr("-j", name))


def address(value):
    if not isinstance(value, str) or not re.fullmatch(r"(?:0x)?[0-9a-fA-F]+", value):
        raise ValueError("Dirección de ventana inválida.")
    return "0x" + value.removeprefix("0x").lower()


def lua_string(value):
    return json.dumps(value, ensure_ascii=False)


def workspace_selector(name):
    if not isinstance(name, str) or not name or len(name) > 200 or any(ord(c) < 32 for c in name):
        raise ValueError("Workspace de destino inválido.")
    if re.fullmatch(r"[1-9][0-9]*", name):
        return name
    return lua_string(name if name.startswith("special:") else "name:" + name)


def identity_guard(window, name):
    pid = int(window["pid"])
    if pid <= 0:
        raise ValueError("La ventana no tiene un proceso válido.")
    stable = window.get("stableId")
    guard = f"{name} ~= nil and {name}.pid == {pid}"
    if stable:
        value = int(stable, 16)
        field = f"{name}.stable_id"
        guard += f' and ({field} == {value} or (type({field})=="string" and tonumber({field},16)=={value}))'
    return guard


def guarded(window, operation):
    selector = lua_string("address:" + address(window["address"]))
    command = (f"local w = hl.get_window({selector}); "
               f"if {identity_guard(window, 'w')} then {operation(selector)} end")
    hypr("eval", command)


def focus_and_raise(selector):
    # Focus can be a no-op for an already active window below another floater.
    # Raise the explicitly selected window, never whichever window has focus.
    return (f'hl.dispatch(hl.dsp.focus({{ window = {selector} }})); '
            f'if w.floating then hl.dispatch(hl.dsp.window.alter_zorder({{ window = {selector}, mode = "top" }})) end')


def wait_workspace(target, expected, expected_pid=None):
    for _ in range(15):
        current = next((w for w in query("clients") if address(w["address"]) == target), None)
        if current is None:
            raise ValueError("La ventana se cerró durante la operación.")
        if expected_pid is not None and int(current.get("pid", -1)) != expected_pid:
            raise ValueError("La dirección ahora pertenece a otra ventana.")
        if current.get("workspace", {}).get("name") == expected:
            return
        time.sleep(.04)
    raise RuntimeError("Hyprland no confirmó el cambio de workspace.")


def geometry_record(window):
    at, size = window.get("at"), window.get("size")
    if not valid_pair(at) or not valid_pair(size, positive=True):
        return None
    monitor = next((m for m in query("monitors") if m.get("id") == window.get("monitor")), {})
    return {"at": at, "size": size, "floating": bool(window.get("floating")),
            "freeFloating": any(t.removesuffix("*") == "geometry-free-floating" for t in window.get("tags", [])),
            "fullscreen": int(window.get("fullscreen", 0)), "fullscreenClient": int(window.get("fullscreenClient", 0)),
            "monitorName": monitor.get("name", ""), "monitorOrigin": [monitor.get("x", 0), monitor.get("y", 0)]}


def valid_pair(value, positive=False):
    return (isinstance(value, list) and len(value) == 2
            and all(type(n) in (int, float) and math.isfinite(n) and abs(n) < 1000000
                    and (not positive or n > 0) for n in value))


def sync_visuals(window, output=""):
    # The native operation only settles this window's own animation goals.
    stable = int(window.get("stableId", "0"), 16)
    output_arg = f',false,{lua_string(output)}' if output else ""
    return (f'hl.plugin.quickshell_snap.sync_dock_visuals({lua_string(address(window["address"]))},{int(window["pid"])},{stable}{output_arg}); ')


def effect_operation(window, operation, effect_id, output=""):
    if not isinstance(output, str) or len(output) > 200 or any(ord(c) < 32 for c in output):
        raise ValueError("Monitor de animación inválido.")
    # Replacing the generation makes an older timer unable to reveal a newer
    # restore animation for the same window. The timer survives shell reloads.
    key = lua_string("address:" + address(window["address"]))
    ident = lua_string(effect_id)
    stable = f' and (target.stable_id=={int(window["stableId"],16)} or (type(target.stable_id)=="string" and tonumber(target.stable_id,16)=={int(window["stableId"],16)}))' if window.get("stableId") else ""
    sync = sync_visuals(window, output)
    return ('if not (hl.plugin and hl.plugin.quickshell_snap and hl.plugin.quickshell_snap.sync_dock_visuals) then error("El puente de animación del dock no está disponible.") end; '
            f'if not _G.__qsDockGenieRule4 then _G.__qsDockGenieRule4 = hl.window_rule({{name="quickshell-dock-genie-atomic-handoff",match={{tag="^quickshell-dock-genie$"}},no_anim=true,no_blur=true,no_shadow=true,opacity="0 override 0 override 0 override"}}) end; '
            '_G.__qsDockGenieTimers=_G.__qsDockGenieTimers or {}; '
            f'local effect={{id={ident}}}; _G.__qsDockGenieTimers[{key}]=effect; '
            f'hl.dispatch(hl.dsp.window.tag({{window={key},tag="+quickshell-dock-genie"}})); '
            'hl.exec_scheduled_prop_refresh_immediately(); ' + sync +
            f'local function cleanup() if _G.__qsDockGenieTimers[{key}]~=effect then return end; '
            f'_G.__qsDockGenieTimers[{key}]=nil; local target=hl.get_window({key}); '
            f'if target and target.pid=={window["pid"]}{stable} then hl.dispatch(hl.dsp.window.tag({{window={key},tag="-quickshell-dock-genie"}}));hl.exec_scheduled_prop_refresh_immediately(); '
            + sync + 'end end; '
            f'local ok,err=pcall(function() {operation}; {sync} end); '
            'local scheduled,timer=pcall(hl.timer,cleanup,{timeout=1800,type="oneshot"}); '
            'if scheduled then effect.timer=timer else cleanup() end; if not ok then cleanup();error(err) end')


def restore_geometry(window, original):
    geometry = original.get("geometry") or geometry_record(window)
    if geometry is None:
        return ""
    if not isinstance(geometry, dict) or not valid_pair(geometry.get("at")) or not valid_pair(geometry.get("size"), True) or not valid_pair(geometry.get("monitorOrigin")):
        raise ValueError("Geometría de restauración inválida.")
    for field in ("fullscreen", "fullscreenClient"):
        if type(geometry.get(field, 0)) is not int or not 0 <= geometry.get(field, 0) <= 3:
            raise ValueError("Estado de restauración inválido.")
    if type(geometry.get("floating")) is not bool or type(geometry.get("freeFloating")) is not bool:
        raise ValueError("Tipo de ventana de restauración inválido.")
    # JSON vectors/booleans are emitted as Lua literals, never interpolated text.
    values = [*geometry["at"], *geometry["size"], *geometry["monitorOrigin"]]
    args = ",".join(str(n) for n in values)
    args += "," + str(geometry["floating"]).lower() + "," + str(geometry["freeFloating"]).lower()
    return (f'require("config.window_geometry").restore_dock(w,{args}); '
            f'hl.dispatch(hl.dsp.window.fullscreen_state({{window="address:{address(window["address"])}",internal={geometry.get("fullscreen",0)},client={geometry.get("fullscreenClient",0)}}})); ')


def swap_windows(window, other, source):
    if window["address"] == other["address"] or not other.get("mapped", True):
        raise ValueError("Elige otra ventana disponible.")
    if source == PARKING_WORKSPACE or other.get("workspace", {}).get("name") != source:
        raise ValueError("Las dos ventanas deben seguir en el mismo espacio.")
    if window.get("fullscreen") or other.get("fullscreen"):
        raise ValueError("Sal de pantalla completa para intercambiar las ventanas.")

    workspace_selector(source)
    workspace = lua_string(source)
    first = lua_string("address:" + address(window["address"]))
    second = lua_string("address:" + address(other["address"]))
    command = (f"local w = hl.get_window({first}); local other = hl.get_window({second}); "
               f"if not ({identity_guard(window, 'w')} and {identity_guard(other, 'other')} "
               f"and w.mapped and other.mapped and w.workspace and other.workspace "
               f"and w.workspace.name == {workspace} and other.workspace.name == {workspace}) "
               'then error("Las ventanas cambiaron durante el arrastre.") end; '
               f"hl.dispatch(hl.dsp.window.swap({{ window = {first}, target = {second} }}))")
    try:
        result = hypr("eval", command)
    except subprocess.CalledProcessError as exc:
        raise RuntimeError("Hyprland no pudo intercambiar las ventanas.") from exc
    if result != "ok":
        raise RuntimeError("Hyprland no pudo intercambiar las ventanas.")


def act(request):
    action = request.get("action")
    if action not in ("minimize", "restore", "activate", "close", "move", "swap", "finishAnimation"):
        raise ValueError("Acción del dock desconocida.")
    if action in ("move", "swap") and (type(request.get("expectedPid")) is not int or request["expectedPid"] <= 0):
        raise ValueError("Falta la identidad de la ventana que quieres mover.")
    value = query("activewindow").get("address", "") if request.get("active") else request.get("address")
    target = address(value)
    clients = query("clients")
    window = next((w for w in clients if address(w["address"]) == target), None)
    if window is None or not window.get("mapped", True):
        raise ValueError("La ventana ya no está disponible.")
    if request.get("expectedPid") is not None and int(request["expectedPid"]) != int(window["pid"]):
        raise ValueError("La dirección ahora pertenece a otra ventana.")
    expected_stable = request.get("expectedStableId")
    if expected_stable is not None and (type(expected_stable) is not int or expected_stable <= 0
            or int(window.get("stableId", "0"), 16) != expected_stable):
        raise ValueError("La identidad de la ventana cambió durante la solicitud.")
    if action == "finishAnimation":
        effect_id = request.get("effectId")
        if not isinstance(effect_id, str) or not re.fullmatch(r"[0-9a-f]{1,32}", effect_id):
            raise ValueError("Identidad de animación inválida.")
        def finish(selector):
            return (f'local effect=_G.__qsDockGenieTimers and _G.__qsDockGenieTimers[{selector}]; '
                    f'if effect and effect.id=={lua_string(effect_id)} then _G.__qsDockGenieTimers[{selector}]=nil; '
                    f'hl.dispatch(hl.dsp.window.tag({{window={selector},tag="-quickshell-dock-genie"}}));hl.exec_scheduled_prop_refresh_immediately(); '
                    + sync_visuals(window) + 'end')
        guarded(window, finish)
        return {"ok": True, "action": action, "address": target}
    effect_id = f"{time.monotonic_ns():x}" if request.get("animated") is True else None
    source = window.get("workspace", {}).get("name", "")
    record = {"address": target, "pid": int(window["pid"]),
              "appClass": window.get("class", ""), "workspace": source,
              "pinned": bool(window.get("pinned")), "monitor": window.get("monitor")}
    if action == "swap":
        other_address = address(request.get("targetAddress"))
        other_pid = request.get("targetPid")
        other_stable = request.get("targetStableId")
        other = next((w for w in clients if address(w["address"]) == other_address), None)
        if (other is None or type(other_pid) is not int or other_pid <= 0 or other_pid != other["pid"]
                or (other_stable is not None and (type(other_stable) is not int or other_stable <= 0
                    or other_stable != int(other.get("stableId", "0"), 16)))):
            raise ValueError("La ventana de destino cambió durante el arrastre.")
        if request.get("expectedWorkspace") != source:
            raise ValueError("La ventana cambió de espacio durante el arrastre.")
        swap_windows(window, other, source)
        return {"ok": True, "action": action, "address": target, "workspace": source}
    if action == "move":
        destination = request.get("workspace")
        if source == PARKING_WORKSPACE or destination == PARKING_WORKSPACE:
            raise ValueError("Las ventanas minimizadas se restauran desde el dock.")
        if request.get("expectedWorkspace") != source:
            raise ValueError("La ventana cambió de espacio durante la selección.")
        selected = workspace_selector(destination)
        workspace_selector(source)
        if source != destination:
            def move(selector):
                return (f'if w.mapped and w.workspace and w.workspace.name == {lua_string(source)} then '
                        f'hl.dispatch(hl.dsp.window.move({{ window = {selector}, workspace = {selected}, follow = false }})) '
                        'else error("La ventana cambió de espacio durante el movimiento.") end')
            guarded(window, move)
            wait_workspace(target, destination, int(window["pid"]))
        return {"ok": True, "action": action, "address": target, "workspace": destination}
    if action == "minimize":
        if source == PARKING_WORKSPACE:
            return {"ok": True, "action": action, "record": None, "address": target}
        workspace_selector(source)  # Validate the origin before changing anything.
        record["stableId"] = window.get("stableId")
        record["geometry"] = geometry_record(window)
        def minimize(selector):
            unpin = f'hl.dispatch(hl.dsp.window.pin({{ window = {selector}, action = "unset" }})); ' if record["pinned"] else ""
            move = unpin + f'hl.dispatch(hl.dsp.window.move({{ window = {selector}, workspace = "{PARKING_WORKSPACE}", follow = false }}))'
            if request.get("animated") is not True:
                return move
            return effect_operation(window, move, effect_id, request.get("animationOutput", ""))

        guarded(window, minimize)
        wait_workspace(target, PARKING_WORKSPACE)
    elif action == "restore":
        original = request.get("record") or {}
        if original and int(original.get("pid", -1)) != int(window["pid"]):
            raise ValueError("La identidad de la ventana minimizada cambió.")
        if original.get("stableId") and original["stableId"] != window.get("stableId"):
            raise ValueError("La identidad estable de la ventana minimizada cambió.")
        geometry = restore_geometry(window, original)
        destination = original.get("workspace") or request.get("workspace")
        if not destination or destination == PARKING_WORKSPACE:
            monitors = query("monitors")
            monitor = next((m for m in monitors if m.get("focused")), monitors[0] if monitors else {})
            destination = monitor.get("activeWorkspace", {}).get("name", "1")
        selected = workspace_selector(destination)
        def restore(selector):
            move = f'hl.dispatch(hl.dsp.window.move({{ window = {selector}, workspace = {selected}, follow = true }})); '
            pin = f'hl.dispatch(hl.dsp.window.pin({{ window = {selector}, action = "set" }})); ' if original.get("pinned") else ""
            clear_effect = f'hl.dispatch(hl.dsp.window.tag({{window={selector},tag="-quickshell-dock-genie"}})); '
            operation = move + geometry + pin + focus_and_raise(selector)
            return effect_operation(window, operation, effect_id, request.get("animationOutput", "")) if effect_id else clear_effect + operation
        guarded(window, restore)
        wait_workspace(target, destination)
    elif action == "activate":
        if source == PARKING_WORKSPACE:
            raise ValueError("La ventana está minimizada; utiliza restaurar.")
        guarded(window, focus_and_raise)
    else:
        guarded(window, lambda selector: f'hl.dispatch(hl.dsp.window.close({{ window = {selector} }}))')
    result = {"ok": True, "action": action, "address": target, "record": record if action == "minimize" else None, "effectId": effect_id}
    if action == "restore" and effect_id:
        current = next((w for w in query("clients") if address(w["address"]) == target and w["pid"] == window["pid"] and w.get("stableId") == window.get("stableId")), None)
        if current:
            result["geometry"] = {"at": current["at"], "size": current["size"], "monitor": current["monitor"]}
    return result


def main():
    try:
        request = json.loads(sys.stdin.readline())
        if not isinstance(request, dict):
            raise ValueError("Solicitud inválida.")
        result = act(request)
    except (ValueError, KeyError, TypeError, RuntimeError, OSError, subprocess.SubprocessError) as error:
        result = {"ok": False, "error": str(error)}
    print(json.dumps(result, ensure_ascii=False))


if __name__ == "__main__":
    main()
