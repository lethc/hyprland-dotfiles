"""Ownership isolation checks; no host settings or session D-Bus are used."""
import importlib.util
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch


source = Path(__file__).parents[1] / "gtk_runtime.py"
spec = importlib.util.spec_from_file_location("gtk_runtime", source)
gtk_runtime = importlib.util.module_from_spec(spec)
spec.loader.exec_module(gtk_runtime)


class GtkOwnershipTest(unittest.TestCase):
    def test_config_preserves_other_modules_and_comments(self):
        before = ("# Personal settings\n[Module-device_automounter]\nautoload=false\n"
                  "\n[Module-gtkconfig]\n# Isolate GTK\nautoload=true\nother=kept\n"
                  "\n[Other]\nvalue=untouched\n")
        after = gtk_runtime.disabled_kded_config(before)
        self.assertEqual(after, before.replace("autoload=true", "autoload=false"))
        self.assertEqual(gtk_runtime.disabled_kded_config(after), after)

    def test_missing_key_and_section(self):
        self.assertEqual(gtk_runtime.disabled_kded_config("[Module-gtkconfig]\nother=yes\n[Other]\nx=1\n"),
                         "[Module-gtkconfig]\nother=yes\nautoload=false\n[Other]\nx=1\n")
        self.assertEqual(gtk_runtime.disabled_kded_config("[Other]\nx=1"),
                         "[Other]\nx=1\n\n[Module-gtkconfig]\nautoload=false\n")

    def test_persistent_write_uses_config_home_and_preserves_permissions(self):
        with tempfile.TemporaryDirectory() as directory:
            config = Path(directory)
            target = config / "kded5rc"
            target.write_text("[Other]\nx=1\n")
            target.chmod(0o640)
            with patch.dict(os.environ, {"XDG_CONFIG_HOME": directory}):
                self.assertEqual(gtk_runtime.disable_kde_gtk_autoload(Path(directory)), [])
                first = target.stat().st_mtime_ns
                self.assertEqual(gtk_runtime.disable_kde_gtk_autoload(Path(directory)), [])
            self.assertEqual(target.stat().st_mtime_ns, first)
            self.assertEqual(target.stat().st_mode & 0o777, 0o640)
            self.assertIn("[Other]\nx=1\n", target.read_text())

    def test_absent_daemons_are_never_activated(self):
        calls = []
        def execute(command, **kwargs):
            calls.append(command)
            return subprocess.CompletedProcess(command, 0, "(false,)\n", "")
        with patch.object(gtk_runtime.shutil, "which", return_value="/usr/bin/gdbus"), \
             patch.object(gtk_runtime.subprocess, "run", side_effect=execute):
            self.assertEqual(gtk_runtime.unload_kde_gtk_sync(), [])
        self.assertEqual(len(calls), 2)
        self.assertTrue(all(command[4] == "org.freedesktop.DBus" for command in calls))
        self.assertTrue(all("org.freedesktop.DBus.NameHasOwner" in command for command in calls))

    def test_only_running_gtk_writer_is_unloaded(self):
        calls = []
        state = {"loaded": True}
        def execute(command, **kwargs):
            calls.append(command)
            method = command[command.index("--method") + 1]
            if method.endswith("NameHasOwner"):
                output = "(true,)" if command[-1].endswith("6") else "(false,)"
            elif method.endswith("loadedModules"):
                output = "(['other', 'gtkconfig'],)" if state["loaded"] else "(['other'],)"
            elif method.endswith("unloadModule"):
                state["loaded"] = False
                output = "(true,)"
            else:
                output = "()"
            return subprocess.CompletedProcess(command, 0, output, "")
        with patch.object(gtk_runtime.shutil, "which", return_value="/usr/bin/gdbus"), \
             patch.object(gtk_runtime.subprocess, "run", side_effect=execute):
            self.assertEqual(gtk_runtime.unload_kde_gtk_sync(), [])
        unloads = [c for c in calls if "org.kde.kded6.unloadModule" in c]
        self.assertEqual(len(unloads), 1)
        self.assertEqual(unloads[0][-1], "gtkconfig")
        self.assertFalse(state["loaded"])


if __name__ == "__main__":
    unittest.main()
