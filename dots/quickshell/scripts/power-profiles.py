#!/usr/bin/env python3
"""Read and select the profiles advertised by power-profiles-daemon."""

import json
import sys

from gi.repository import Gio, GLib


SERVICE = "org.freedesktop.UPower.PowerProfiles"
OBJECT = "/org/freedesktop/UPower/PowerProfiles"
PROPERTIES = "org.freedesktop.DBus.Properties"
PROFILES = ("power-saver", "balanced", "performance")


def call(bus, method, parameters, reply_type=None):
    return bus.call_sync(
        SERVICE, OBJECT, PROPERTIES, method, parameters, reply_type,
        Gio.DBusCallFlags.NONE, 2000, None,
    )


def read_profiles(bus):
    (properties,) = call(
        bus, "GetAll", GLib.Variant("(s)", (SERVICE,)),
        GLib.VariantType.new("(a{sv})"),
    ).unpack()
    advertised = {entry.get("Profile") for entry in properties.get("Profiles", [])}
    return {
        "profiles": [profile for profile in PROFILES if profile in advertised],
        "active": properties.get("ActiveProfile", ""),
    }


def select_profile(bus, state, profile):
    if profile not in state["profiles"]:
        return {**state, "error": "change-failed"}
    try:
        call(bus, "Set", GLib.Variant(
            "(ssv)", (SERVICE, "ActiveProfile", GLib.Variant("s", profile)),
        ))
        state = read_profiles(bus)
    except GLib.Error:
        return {**state, "error": "change-failed"}
    if state["active"] != profile:
        state["error"] = "change-failed"
    return state


def main():
    try:
        bus = Gio.bus_get_sync(Gio.BusType.SYSTEM, None)
        state = read_profiles(bus)
    except GLib.Error as error:
        name = Gio.dbus_error_get_remote_error(error)
        missing = name in {
            "org.freedesktop.DBus.Error.ServiceUnknown",
            "org.freedesktop.DBus.Error.NameHasNoOwner",
        }
        print(json.dumps({"error": "unavailable" if missing else "read-failed"}))
        return

    if len(sys.argv) > 1:
        state = select_profile(bus, state, sys.argv[1])
    print(json.dumps(state))


if __name__ == "__main__":
    main()
