import importlib.util
import json
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location("arch_updates", Path(__file__).parents[1] / "scripts/arch-updates.py")
updates = importlib.util.module_from_spec(spec)
spec.loader.exec_module(updates)


class ArchUpdatesTests(unittest.TestCase):
    def result(self, code=0, out="", err=""):
        return subprocess.CompletedProcess([], code, out, err)

    def test_versions_epochs_and_duplicate_packages(self):
        parsed = updates.parse_updates("zlib 1:2-1 -> 1:3-1\nfoo-git r1-1 -> r2-1\nzlib 1:2-1 -> 1:3-1\n", "repo")
        self.assertEqual([p["name"] for p in parsed], ["foo-git", "zlib"])
        self.assertEqual(parsed[1]["newVersion"], "1:3-1")
        with self.assertRaises(ValueError):
            updates.parse_updates("a response that isn't an update", "repo")

    def test_checkupdates_exit_two_is_a_successful_empty_check(self):
        with patch.object(updates.subprocess, "run", return_value=self.result(2)):
            state = updates.check_source("repo", ["checkupdates"], {}, {}, 100)
        self.assertEqual(state, dict(available=True, updates=[], error="", lastSuccess=100))

    def test_yay_quiet_exit_one_clears_previously_available_updates(self):
        previous = dict(updates=[{"name":"already-upgraded"}], lastSuccess=50)
        with patch.object(updates.subprocess, "run", return_value=self.result(1)):
            state = updates.check_source("aur", ["/usr/bin/yay", "-Qua"], {}, previous, 100)
        self.assertEqual(state, dict(available=True, updates=[], error="", lastSuccess=100))

    def test_yay_network_errors_and_nonempty_failures_are_not_empty_success(self):
        previous = dict(updates=[{"name":"kept"}], lastSuccess=50)
        for result in [self.result(1, err="AUR connection failed"),
                       self.result(1, out="unexpected diagnostic"), self.result(2), self.result(-15)]:
            with patch.object(updates.subprocess, "run", return_value=result):
                state = updates.check_source("aur", ["/usr/bin/yay", "-Qua"], {}, previous, 100)
            self.assertTrue(state["error"])
            self.assertEqual(state["updates"], previous["updates"])
            self.assertEqual(state["lastSuccess"], 50)
        with patch.object(updates.subprocess, "run", return_value=self.result(1)):
            for source, command in [("repo", ["checkupdates"]), ("aur", ["unverified-helper"])]:
                self.assertTrue(updates.check_source(source, command, {}, previous, 100)["error"])

    def test_failures_do_not_replace_old_results_with_false_zero(self):
        previous = dict(updates=[{"name":"kept"}], lastSuccess=50)
        for result in [self.result(1, err="offline"), self.result(0, "malformed output")]:
            with patch.object(updates.subprocess, "run", return_value=result):
                state = updates.check_source("repo", ["checkupdates"], {}, previous, 100)
            self.assertTrue(state["error"])
            self.assertEqual(state["updates"], previous["updates"])
            self.assertEqual(state["lastSuccess"], 50)

    def test_timeout_is_bounded_and_previous_results_survive(self):
        with patch.object(updates.subprocess, "run", side_effect=subprocess.TimeoutExpired("checkupdates", 90)):
            state = updates.check_source("repo", ["checkupdates"], {}, {"lastSuccess":50}, 100)
        self.assertTrue(state["error"])
        self.assertEqual(state["lastSuccess"], 50)

    def test_missing_dependencies_are_distinct_from_a_clean_system(self):
        self.assertTrue(updates.check_source("repo", None, {}, {}, 100)["error"])
        self.assertFalse(updates.check_source("aur", None, {}, {}, 100)["available"])

    def test_isolated_database_cache_and_installed_database_invalidation(self):
        with tempfile.TemporaryDirectory() as tmp:
            cache = Path(tmp)
            with patch.object(updates.time, "time", return_value=10000), \
                 patch.object(updates, "database_stamp", return_value=123), \
                 patch.object(updates.shutil, "which", side_effect=lambda name: "/usr/bin/"+name), \
                 patch.object(updates.subprocess, "run", return_value=self.result(0, "pkg 1-1 -> 2-1\n")) as run:
                first = updates.collect(cache)
                self.assertEqual(run.call_count, 2)
                commands = [call.args[0] for call in run.call_args_list]
                self.assertIn(["checkupdates", "--nocolor"], commands)
                self.assertIn(["/usr/bin/yay", "-Qua", "--color", "never"], commands)
                for call in run.call_args_list:
                    self.assertEqual(call.kwargs["env"]["CHECKUPDATES_DB"], str(cache / "checkupdates-db"))
                    self.assertEqual(call.kwargs["timeout"], 90)
                self.assertEqual(updates.collect(cache), first)
                self.assertEqual(run.call_count, 2)
                updates.collect(cache, force=True)
                self.assertEqual(run.call_count, 4)
                with patch.object(updates, "database_stamp", return_value=456):
                    updates.collect(cache)
                self.assertEqual(run.call_count, 6)

    def test_invalid_cache_is_discarded(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp)/"updates.json"
            for value in [None, [], {"version":1,"sources":{"repo":"invalid"},"checkedAt":1}]:
                path.write_text(json.dumps(value))
                self.assertEqual(updates.read_cache(path), {})

    def test_failed_checks_retry_soon_instead_of_waiting_thirty_minutes(self):
        with tempfile.TemporaryDirectory() as tmp, \
             patch.object(updates, "database_stamp", return_value=123), \
             patch.object(updates.shutil, "which", return_value="/usr/bin/helper"), \
             patch.object(updates.subprocess, "run", return_value=self.result(1, err="offline")) as run:
            with patch.object(updates.time, "time", return_value=10000):
                updates.collect(Path(tmp))
            with patch.object(updates.time, "time", return_value=10030):
                updates.collect(Path(tmp))
            self.assertEqual(run.call_count, 2)
            with patch.object(updates.time, "time", return_value=10061):
                updates.collect(Path(tmp))
            self.assertEqual(run.call_count, 4)


if __name__ == "__main__":
    unittest.main()
