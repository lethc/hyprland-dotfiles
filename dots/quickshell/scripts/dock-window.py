"""Move explicitly selected Hyprland windows to/from the dock's scratchpad.

No focus-based dispatcher is used for a window action. Requests arrive as JSON
on stdin; every move checks both the address and process identity.
"""
import json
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


def guarded(window, operation):
    selector = lua_string("address:" + address(window["address"]))
    pid = int(window["pid"])
    if pid <= 0:
        raise ValueError("La ventana no tiene un proceso válido.")
    stable = window.get("stableId")
    stable_guard = f" and w.stable_id == {int(stable, 16)}" if stable else ""
    command = (f"local w = hl.get_window({selector}); "
               f"if w ~= nil and w.pid == {pid}{stable_guard} then {operation(selector)} end")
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


def act(request):
    action = request.get("action")
    if action not in ("minimize", "restore", "activate", "close", "move"):
        raise ValueError("Acción del dock desconocida.")
    if action == "move" and (type(request.get("expectedPid")) is not int or request["expectedPid"] <= 0):
        raise ValueError("Falta la identidad de la ventana que quieres mover.")
    value = query("activewindow").get("address", "") if request.get("active") else request.get("address")
    target = address(value)
    window = next((w for w in query("clients") if address(w["address"]) == target), None)
    if window is None or not window.get("mapped", True):
        raise ValueError("La ventana ya no está disponible.")
    if request.get("expectedPid") is not None and int(request["expectedPid"]) != int(window["pid"]):
        raise ValueError("La dirección ahora pertenece a otra ventana.")
    expected_stable = request.get("expectedStableId")
    if expected_stable is not None and (type(expected_stable) is not int or expected_stable <= 0
            or int(window.get("stableId", "0"), 16) != expected_stable):
        raise ValueError("La identidad de la ventana cambió durante la solicitud de minimizar.")
    source = window.get("workspace", {}).get("name", "")
    record = {"address": target, "pid": int(window["pid"]),
              "appClass": window.get("class", ""), "workspace": source,
              "pinned": bool(window.get("pinned")), "monitor": window.get("monitor")}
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
        def minimize(selector):
            unpin = f'hl.dispatch(hl.dsp.window.pin({{ window = {selector}, action = "unset" }})); ' if record["pinned"] else ""
            move = unpin + f'hl.dispatch(hl.dsp.window.move({{ window = {selector}, workspace = "{PARKING_WORKSPACE}", follow = false }}))'
            if request.get("animated") is not True:
                return move
            # A transient tag rule suppresses only the compositor's duplicate
            # fade. Existing per-window property overrides remain untouched.
            return (f'if not _G.__qsDockGenieRule2 then _G.__qsDockGenieRule2 = hl.window_rule({{name="quickshell-dock-genie-snapshot",match={{tag="^quickshell-dock-genie$"}},no_anim=true,opacity="0 override"}}) end; '
                    f'hl.dispatch(hl.dsp.window.tag({{window={selector},tag="+quickshell-dock-genie"}})); '
                    'hl.exec_scheduled_prop_refresh_immediately(); '
                    f'local ok,err=pcall(function() {move} end); '
                    f'local function cleanup() if _G.__qsDockGenieTimers then _G.__qsDockGenieTimers[{selector}]=nil end; local target=hl.get_window({selector}); if target and target.pid=={window["pid"]} then hl.dispatch(hl.dsp.window.tag({{window={selector},tag="-quickshell-dock-genie"}})) end end; '
                    f'local scheduled,timer=pcall(hl.timer,cleanup,{{timeout=1200,type="oneshot"}}); if scheduled then _G.__qsDockGenieTimers=_G.__qsDockGenieTimers or {{}}; _G.__qsDockGenieTimers[{selector}]=timer else cleanup() end; if not ok then cleanup();error(err) end')

        guarded(window, minimize)
        wait_workspace(target, PARKING_WORKSPACE)
    elif action == "restore":
        original = request.get("record") or {}
        if original and int(original.get("pid", -1)) != int(window["pid"]):
            raise ValueError("La identidad de la ventana minimizada cambió.")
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
            return clear_effect + move + pin + focus_and_raise(selector)
        guarded(window, restore)
        wait_workspace(target, destination)
    elif action == "activate":
        if source == PARKING_WORKSPACE:
            raise ValueError("La ventana está minimizada; utiliza restaurar.")
        guarded(window, focus_and_raise)
    else:
        guarded(window, lambda selector: f'hl.dispatch(hl.dsp.window.close({{ window = {selector} }}))')
    return {"ok": True, "action": action, "address": target, "record": record if action == "minimize" else None}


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
