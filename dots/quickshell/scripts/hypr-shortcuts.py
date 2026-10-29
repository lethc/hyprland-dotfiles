#!/usr/bin/env python3
"""Read the active compositor's bindings; never execute a listed command."""

import json
import re
import subprocess
import sys

MODIFIERS = ((64, "Super"), (4, "Ctrl"), (8, "Alt"), (1, "Shift"), (128, "Meta"))
KEY_NAMES = {
    "RETURN": "Enter",
    "SPACE": "Espacio",
    "TAB": "Tab",
    "PERIOD": ".",
    "LEFT": "←",
    "RIGHT": "→",
    "UP": "↑",
    "DOWN": "↓",
    "PRINT": "Impr Pant",
    "MOUSE:272": "Botón izquierdo",
    "MOUSE:273": "Botón derecho",
    "MOUSE_UP": "Rueda arriba",
    "MOUSE_DOWN": "Rueda abajo",
}


def catalog(bindings):
    groups = {}
    for binding in bindings:
        description = str(binding.get("description") or "")
        if description.startswith("quickshell-internal:"):
            continue
        match = re.fullmatch(r"(\d+) (.+?) \| (.+)", description)
        order, category, action = (
            (int(match[1]), match[2], match[3])
            if match
            else (
                99,
                "Otros atajos activos",
                description or str(binding.get("dispatcher") or "Acción personalizada"),
            )
        )
        key = str(binding.get("key") or "")
        if not key:
            key = "Código físico " + str(binding.get("keycode", "?"))
        key = KEY_NAMES.get(key.upper(), key)
        modifiers = [
            name for mask, name in MODIFIERS if int(binding.get("modmask", 0)) & mask
        ]
        shortcut = " + ".join(modifiers + [key])
        submap = str(binding.get("submap") or "")
        if submap:
            shortcut += " · modo " + submap
        if binding.get("release"):
            shortcut += " · al soltar"
        item = {"shortcut": shortcut, "action": action}
        group = groups.setdefault((order, category), [])
        # Keep compositor registration order within each category (including 1–10).
        group.append(item)
    return [
        {"category": name, "items": items}
        for (_, name), items in sorted(groups.items())
    ]


def main():
    try:
        response = subprocess.run(
            ["hyprctl", "-j", "binds"],
            check=True,
            capture_output=True,
            text=True,
            timeout=4,
        )
        bindings = json.loads(response.stdout)
        if not isinstance(bindings, list) or not all(
            isinstance(item, dict) for item in bindings
        ):
            raise ValueError("Invalid compositor response")
        print(
            json.dumps({"groups": catalog(bindings), "error": ""}, ensure_ascii=False)
        )
    except (OSError, subprocess.SubprocessError, ValueError) as error:
        print(
            json.dumps(
                {
                    "groups": [],
                    "error": "No se pudieron leer los atajos activos de Hyprland: "
                    + str(error),
                },
                ensure_ascii=False,
            )
        )
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
