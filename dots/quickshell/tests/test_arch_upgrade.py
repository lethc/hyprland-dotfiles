import importlib.util
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

SCRIPT = Path(__file__).parents[1] / "scripts/arch-upgrade.py"
spec = importlib.util.spec_from_file_location("arch_upgrade", SCRIPT)
upgrade = importlib.util.module_from_spec(spec)
spec.loader.exec_module(upgrade)


def parse(lines, tool="pacman"):
    parser = upgrade.OutputParser(tool)
    found = [item for item in (parser.feed(line) for line in lines) if item]
    return parser, found


class OutputParserTests(unittest.TestCase):
    def test_scriptlet_and_pacnew_lines_belong_to_the_package_being_upgraded(self):
        parser, found = parse([
            ":: Synchronizing package databases...", "resolving dependencies...",
            "warning: foo: local (2-1) is newer than extra (1-1)",
            ":: Processing package changes...", "upgrading dust...", "upgrading fd...",
            "warning: /etc/fd/config installed as /etc/fd/config.pacnew",
            "(3/3) upgrading linux                        [######] 100%",
            "==> The new kernel takes effect after a reboot.",
            "removing old-thing...",
        ])
        self.assertEqual(found, [
            ("pacman", "warning", "warning: foo: local (2-1) is newer than extra (1-1)"),
            ("fd", "warning", "warning: /etc/fd/config installed as /etc/fd/config.pacnew"),
            ("linux", "info", "==> The new kernel takes effect after a reboot."),
        ])
        self.assertEqual(parser.changed, {"dust", "fd", "linux"})

    def test_hooks_report_only_warnings_under_the_hook_name(self):
        _, found = parse([
            ":: Running post-transaction hooks...", "(1/2) Arming ConditionNeedsUpdate...",
            "(2/2) Updating linux initcpios...", "==> Building image from preset",
            "==> WARNING: Possibly missing firmware for module: 'qla2xxx'", "==> Image generation successful",
        ])
        self.assertEqual(found, [("Updating linux initcpios", "warning",
                                  "==> WARNING: Possibly missing firmware for module: 'qla2xxx'")])

    def test_makepkg_build_output_is_noise_but_helper_notices_and_errors_are_kept(self):
        parser, found = parse([
            " -> Flagged Out Of Date AUR Packages:  foo-git",
            "==> Making package: foo-bin 1.1-1 (date)", "  -> Downloading foo.tar.gz...",
            "==> WARNING: Skipping verification", "==> ERROR: A failure occurred in build().",
            ":: Searching AUR...",
            "\x1b[1;33m -> Packages not in AUR: bar\x1b[0m",
        ], tool="yay")
        self.assertEqual(found, [("yay", "warning", "Flagged Out Of Date AUR Packages:  foo-git"),
                                 ("yay", "warning", "Packages not in AUR: bar")])
        self.assertEqual(parser.errors, ["==> ERROR: A failure occurred in build()."])

    def test_failures_are_classified(self):
        cases = [
            (["sudo: 3 incorrect password attempts"], "password"),
            (["error: failed retrieving file 'core.db' : Could not resolve host: x"], "network"),
            (["error: failed to init transaction (unable to lock database)"], "lock"),
            ([":: a and b are in conflict. Remove b? [y/N]", "error: unresolvable package conflicts detected"], "conflict"),
            (["error: foo: /usr/bin/foo exists in filesystem"], "conflict"),
            (["error: Partition / too full", "error: not enough free disk space"], "disk"),
            (["error: foo: signature from \"X\" is unknown trust"], "signature"),
            (["==> ERROR: A failure occurred in build()."], "build"),
            (["error: something new"], "unknown"),
        ]
        for lines, expected in cases:
            errors = [l for l in lines if l.startswith(("error:", "sudo:", "==> ERROR:"))]
            self.assertEqual(upgrade.classify(lines, errors, False)[0], expected, lines)
        self.assertEqual(upgrade.classify(cases[1][0], [], True), ("cancelled", ""))
        detail = upgrade.classify(cases[3][0], [], False)[1]
        self.assertEqual(detail, "a and b are in conflict")

    def test_messages_group_by_source_and_are_capped(self):
        sent = []
        messages = upgrade.Messages(lambda *args: sent.append(args), "es", "")
        messages.add("linux", "info", "one")
        messages.add("linux", "warning", "two")
        messages.add("linux", "info", "two")
        for index in range(upgrade.MAX_MESSAGE_NOTIFICATIONS + 2):
            messages.add("pkg%d" % index, "info", "line")
        messages.flush()
        self.assertEqual(sent[0], ("linux", "Aviso de linux", "one\ntwo", "normal", "dialog-warning"))
        self.assertEqual(len(sent), upgrade.MAX_MESSAGE_NOTIFICATIONS)
        self.assertEqual(messages.skipped, 3)

    def test_real_commands_ask_sudo_through_askpass_only(self):
        commands = dict(upgrade.phases(None, "/usr/bin/yay"))
        self.assertEqual(commands["pacman"][:3], ["sudo", "-A", "pacman"])
        self.assertIn("--noconfirm", commands["pacman"])
        self.assertEqual(commands["aur"][:2], ["/usr/bin/yay", "-Sua"])
        self.assertEqual(commands["aur"][commands["aur"].index("--sudoflags") + 1], "-A")
        self.assertEqual([phase for phase, _ in upgrade.phases(None, None)], ["pacman"])
        self.assertTrue(os.access(upgrade.ASKPASS, os.X_OK))


class ProgressTests(unittest.TestCase):
    def feed(self, lines):
        sent = []
        progress = upgrade.Progress(sent.append)
        for line in lines:
            progress.feed(line)
        progress.flush()
        return [e for e in sent if e["event"] == "status"], [l for e in sent if e["event"] == "lines" for l in e["lines"]]

    def test_stages_count_packages_then_hooks(self):
        statuses, lines = self.feed([
            ":: Synchronizing package databases...", " core downloading...", "resolving dependencies...",
            "Packages (2) dust-1.2.8-1  fd-10.5.2-1", "", "checking package integrity...",
            ":: Processing package changes...", "upgrading dust...", "(2/2) upgrading fd   [####] 100%",
            ":: Running post-transaction hooks...", "(1/1) Arming ConditionNeedsUpdate...",
        ])
        self.assertEqual([s["stage"] for s in statuses],
                         ["sync", "sync", "resolve", "check", "install", "install", "install", "hooks", "hooks"])
        self.assertEqual([(s["package"], s["current"], s["total"]) for s in statuses if s["stage"] == "install"][1:],
                         [("dust", 1, 2), ("fd", 2, 2)])
        self.assertEqual((statuses[-1]["package"], statuses[-1]["current"], statuses[-1]["total"]),
                         ("Arming ConditionNeedsUpdate", 1, 1))
        self.assertNotIn("", lines)
        self.assertEqual(len(lines), 10)

    def test_aur_builds_name_the_package(self):
        statuses, _ = self.feed([":: Searching AUR for updates...", "==> Making package: foo-bin 1.1-1 (date)"])
        self.assertEqual(statuses[-1]["stage"], "build")
        self.assertEqual(statuses[-1]["package"], "foo-bin")


class SimulatedRunTests(unittest.TestCase):
    """Drive the runner like Quickshell does, with simulated sudo/pacman/yay."""

    def run_upgrade(self, scenario, answers):
        with tempfile.TemporaryDirectory() as tmp:
            bin_dir = Path(tmp) / "bin"
            bin_dir.mkdir()
            notes = Path(tmp) / "notes.jsonl"
            notifier = bin_dir / "notify-send"
            notifier.write_text("#!%s\nimport json,sys\nopen(%r,'a').write(json.dumps(sys.argv[1:])+'\\n')\n"
                                % (sys.executable, str(notes)))
            notifier.chmod(0o755)
            env = dict(os.environ, XDG_CACHE_HOME=tmp, XDG_RUNTIME_DIR=tmp,
                       PATH=str(bin_dir) + os.pathsep + os.environ["PATH"])
            events = []
            with subprocess.Popen([sys.executable, str(SCRIPT), "run", "--simulate", scenario],
                                  stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, env=env) as process:
                for line in process.stdout:
                    event = json.loads(line)
                    events.append(event)
                    if event["event"] == "password":
                        answer = answers.pop(0)
                        process.stdin.write(json.dumps({"cancel": True} if answer is None else {"password": answer}) + "\n")
                        process.stdin.flush()
                process.wait(timeout=30)
            sent = [json.loads(line) for line in notes.read_text().splitlines()] if notes.exists() else []
            log = (Path(tmp) / "quickshell/arch-updates/last-upgrade.log").read_text()
            leftovers = [p.name for p in Path(tmp).iterdir() if p.name.startswith("qs-upgrade-")]
            return events, sent, log, leftovers

    def test_retry_then_success_reuses_the_password_and_notifies_package_messages(self):
        events, sent, log, leftovers = self.run_upgrade("ok", ["wrong", "prueba"])
        prompts = [e for e in events if e["event"] == "password"]
        self.assertEqual([p["retry"] for p in prompts], [False, True])  # the AUR phase reused it
        self.assertEqual(events[-1]["code"], "ok")
        apps = [args[args.index("-a") + 1] for args in sent]
        self.assertEqual(apps, ["fd", "linux", "Updating linux initcpios", "yay", "ejemplo-bin", "Arch Linux"])
        self.assertIn("4", sent[-1][-1])
        self.assertNotIn("prueba", log + json.dumps(sent))
        self.assertNotIn("wrong", log)
        self.assertEqual(leftovers, [])

    def test_progress_reaches_quickshell(self):
        events, _, _, _ = self.run_upgrade("ok", ["prueba"])
        self.assertEqual([e["tool"] for e in events if e["event"] == "phase"], ["pacman", "yay"])
        stages = [e["stage"] for e in events if e["event"] == "status"]
        self.assertIn("install", stages)
        self.assertEqual(stages[-1], "hooks")
        output = [line for e in events if e["event"] == "lines" for line in e["lines"]]
        self.assertIn("upgrading linux...", output)
        self.assertIn("(1/1) Arming ConditionNeedsUpdate...", output)

    def test_cancel_sends_nothing_and_reports_cancelled(self):
        events, sent, log, _ = self.run_upgrade("ok", [None])
        self.assertEqual(events[-1]["code"], "cancelled")
        self.assertEqual([e["phase"] for e in events if e["event"] == "phase"], ["pacman"])
        self.assertNotIn("upgrading", log)
        self.assertEqual(sent[-1][sent[-1].index("-u") + 1], "critical")

    def test_failures_name_the_problem(self):
        for scenario, code in [("conflict", "conflict"), ("network", "network")]:
            events, sent, _, _ = self.run_upgrade(scenario, ["prueba"])
            self.assertEqual(events[-1]["code"], code)
            self.assertFalse(events[-1]["ok"])
        events, _, _, _ = self.run_upgrade("ok", ["a", "b", "c"])
        self.assertEqual(events[-1]["code"], "password")

    def test_no_prompt_when_sudo_needs_no_password(self):
        events, _, _, _ = self.run_upgrade("nopassword", [])
        self.assertFalse([e for e in events if e["event"] == "password"])
        self.assertTrue(events[-1]["ok"])


if __name__ == "__main__":
    unittest.main()
