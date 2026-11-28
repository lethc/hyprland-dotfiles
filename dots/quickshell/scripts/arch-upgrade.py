"""Run the Arch (pacman) and AUR (yay/paru) upgrade for Quickshell.

Protocol: JSON lines. Quickshell reads events on stdout and answers password
requests on stdin ({"password": "..."} or {"cancel": true}). sudo asks through
arch-upgrade-askpass.py, which talks to this process over a socket in a
private runtime directory, so the password never reaches a file, a log or a
process argument. Package messages and the final result become notifications.

`--simulate SCENARIO` (ok, conflict, network, nopassword) replaces sudo,
pacman and yay with canned output; its sudo accepts the password "prueba"
(or $QS_UPGRADE_SIM_PASSWORD) and changes nothing on the system.
"""
import argparse
import fcntl
import json
import os
from pathlib import Path
import re
import selectors
import shutil
import signal
import socket
import struct
import subprocess
import sys
import tempfile
import time

ASKPASS = Path(__file__).with_name("arch-upgrade-askpass.py")
ANSI = re.compile(r"\x1b\[[0-9;?]*[A-Za-z]")
OPERATION = re.compile(r"^(?:\(\s*\d+/\d+\)\s+)?(installing|upgrading|reinstalling|downgrading|removing)"
                       r"\s+(\S+?)(?:\.\.\.)?(?:\s+\[.*)?$")
HOOK = re.compile(r"^\(\s*\d+/\d+\)\s+(.+?)(?:\.\.\.)?$")
WARNING_WORD = re.compile(r"\b(warning|error)\b", re.IGNORECASE)
MAX_MESSAGE_NOTIFICATIONS = 6
MAX_MESSAGE_LINES = 12

TEXT = {
    "es": {
        "message": "Mensaje de {source}",
        "warning": "Aviso de {source}",
        "ok": "Actualizaciones terminadas",
        "ok.count": "Se actualizaron {count} paquetes.",
        "ok.one": "Se actualizó 1 paquete.",
        "ok.none": "El sistema ya estaba al día.",
        "failed": "No se pudieron completar las actualizaciones",
        "partial": "Arch se actualizó, pero AUR falló",
        "more": "Hubo {count} mensajes más; están en el registro.",
        "log": "Registro: {path}",
        "simulated": " (simulación)",
        "password": "Contraseña incorrecta: sudo rechazó los tres intentos.",
        "cancelled": "Cancelado: no se introdujo la contraseña y no se actualizó nada.",
        "network": "Sin conexión con los servidores de paquetes. Comprueba la red.",
        "conflict": "Conflicto entre paquetes o dependencias: {detail}",
        "lock": "La base de datos de pacman está bloqueada: otro gestor de paquetes está en marcha.",
        "disk": "No hay espacio libre suficiente en el disco.",
        "signature": "Firma o llavero no válidos: {detail}",
        "build": "Falló la compilación de un paquete AUR: {detail}",
        "busy": "Ya hay una actualización en curso.",
        "sudo": "No se pudo usar sudo: {detail}",
        "unknown": "La actualización terminó con un error: {detail}",
    },
    "en": {
        "message": "Message from {source}",
        "warning": "Warning from {source}",
        "ok": "Updates finished",
        "ok.count": "{count} packages were updated.",
        "ok.one": "1 package was updated.",
        "ok.none": "The system was already up to date.",
        "failed": "The updates could not be completed",
        "partial": "Arch was updated, but the AUR failed",
        "more": "There were {count} more messages; they are in the log.",
        "log": "Log: {path}",
        "simulated": " (simulation)",
        "password": "Incorrect password: sudo rejected all three attempts.",
        "cancelled": "Cancelled: no password was entered and nothing was updated.",
        "network": "The package servers could not be reached. Check the network.",
        "conflict": "Package or dependency conflict: {detail}",
        "lock": "The pacman database is locked: another package manager is running.",
        "disk": "There is not enough free disk space.",
        "signature": "Invalid signature or keyring: {detail}",
        "build": "An AUR package failed to build: {detail}",
        "busy": "An update is already running.",
        "sudo": "sudo could not be used: {detail}",
        "unknown": "The update ended with an error: {detail}",
    },
}

# Ordered: the first matching rule names the problem.
FAILURES = [
    ("password", re.compile(r"incorrect password attempt", re.I)),
    ("network", re.compile(r"could not resolve host|failed to synchronize all databases|failed retrieving file"
                           r"|temporary failure in name resolution|network is unreachable|no such host"
                           r"|connection (timed out|refused)|failed to connect|dial tcp", re.I)),
    ("lock", re.compile(r"unable to lock database", re.I)),
    ("disk", re.compile(r"not enough free disk space", re.I)),
    ("conflict", re.compile(r"conflicting (files|dependencies)|are in conflict|unresolvable package conflicts"
                            r"|exists in filesystem|breaks dependency|could not satisfy dependencies"
                            r"|unable to satisfy dependency", re.I)),
    ("signature", re.compile(r"invalid or corrupted package|signature from .* is|pgp signature|could not be looked up"
                             r"|keyring is not writable", re.I)),
    ("build", re.compile(r"==> ERROR:|a failure occurred in|failed to build", re.I)),
    ("sudo", re.compile(r"^sudo: ", re.I)),
]


def text(lang, key, **values):
    return TEXT.get(lang, TEXT["es"])[key].format(**values)


class OutputParser:
    """Attribute pacman/yay/makepkg output lines to the package or hook that printed them."""

    def __init__(self, tool):
        self.tool = tool
        self.section = None
        self.package = None
        self.hook = None
        self.changed = set()
        self.errors = []

    def feed(self, raw):
        """Return (source, level, line) for a line worth showing, else None."""
        line = ANSI.sub("", raw).rstrip()
        stripped = line.strip()
        if not stripped:
            return None
        if stripped.startswith("error:") or stripped.startswith("sudo:") or stripped.startswith("==> ERROR:"):
            self.errors.append(stripped)
        if stripped.startswith("==> Making package:"):
            parts = stripped.split()
            self.section, self.package = "build", parts[3] if len(parts) > 3 else None
            return None
        if stripped.startswith("==> Finished making:"):
            self.section = self.package = None
            return None
        if self.section == "build":
            # makepkg output is build noise; failures are kept in errors.
            if not stripped.startswith(":: "):
                return None
            self.section = self.package = None
        if stripped.startswith(":: Processing package changes"):
            self.section, self.package = "transaction", None
            return None
        if stripped.startswith(":: Running pre-transaction hooks") or stripped.startswith(":: Running post-transaction hooks"):
            self.section, self.package, self.hook = "hooks", None, None
            return None
        if self.section == "hooks":
            match = HOOK.match(stripped)
            if match:
                self.hook = match.group(1)
                return None
            if WARNING_WORD.search(stripped):
                return self.hook or self.tool, "warning", stripped
            return None
        match = OPERATION.match(stripped)
        if match and self.section in (None, "transaction"):
            self.section = "transaction"
            self.package = match.group(2)
            if match.group(1) != "removing":
                self.changed.add(self.package)
            return None
        if stripped.startswith("::"):
            return None
        level = "warning" if re.match(r"(warning|error):", stripped, re.I) else None
        if self.section == "transaction" and self.package:
            # Install scriptlets and pacman's per-package warnings (.pacnew…).
            return self.package, level or ("warning" if WARNING_WORD.search(stripped) else "info"), stripped
        if level and not stripped.startswith("error:"):
            return self.tool, level, stripped
        if self.tool != "pacman" and re.match(r"->\s", stripped):
            # yay/paru notices such as flagged out-of-date or missing packages.
            return self.tool, "warning", stripped.lstrip("-> ").strip()
        return None


TOTAL = re.compile(r"^Packages \((\d+)\)")
COUNTER = re.compile(r"^\(\s*(\d+)/(\d+)\)\s+(.+?)(?:\.\.\.)?(?:\s+\[.*)?$")
STAGES = (
    (":: Synchronizing package databases", "sync"),
    (":: Searching AUR", "search"),
    (":: Starting full system upgrade", "resolve"),
    ("resolving dependencies", "resolve"),
    (":: Retrieving packages", "download"),
    ("checking keyring", "check"),
    ("checking package integrity", "check"),
    ("loading package files", "check"),
    ("checking for file conflicts", "check"),
    ("checking available disk space", "check"),
    (":: Processing package changes", "install"),
    (":: Running pre-transaction hooks", "hooks"),
    (":: Running post-transaction hooks", "hooks"),
)


class Progress:
    """Turn pacman/yay output into the stage the upgrade is in, for the progress view.

    Lines are sent in small batches so a noisy build cannot flood Quickshell.
    """

    def __init__(self, send=None):
        self.send = send or emit
        self.state = {}
        self.pending = []
        self.sent_at = 0.0

    def phase(self):
        self.state = {}

    def update(self, **values):
        if any(self.state.get(key) != value for key, value in values.items()):
            self.state.update(values)
            self.send(dict(self.state, event="status"))

    def feed(self, clean):
        stripped = clean.strip()
        if not stripped:
            return
        self.pending.append(stripped[:400])
        for prefix, stage in STAGES:
            if stripped.startswith(prefix):
                # Hooks are counted on their own: drop the package total.
                self.update(stage=stage, package="", current=0, **({"total": 0} if stage == "hooks" else {}))
                break
        else:
            total = TOTAL.match(stripped)
            operation = OPERATION.match(stripped)
            counter = COUNTER.match(stripped)
            if total:
                self.state["total"] = int(total.group(1))
            elif stripped.startswith("==> Making package:"):
                parts = stripped.split()
                self.update(stage="build", package=parts[3] if len(parts) > 3 else "", current=0)
            elif operation:
                current = int(counter.group(1)) if counter else self.state.get("current", 0) + 1
                self.update(stage="install", action=operation.group(1), package=operation.group(2),
                            current=current, total=int(counter.group(2)) if counter else self.state.get("total", 0))
            elif counter and self.state.get("stage") == "hooks":
                self.update(package=counter.group(3), current=int(counter.group(1)), total=int(counter.group(2)))
            elif self.state.get("stage") in ("sync", "download") and stripped.endswith("downloading..."):
                self.update(stage=self.state["stage"], package=stripped[:-len(" downloading...")])
        self.flush(force=False)

    def flush(self, force=True):
        if self.pending and (force or time.monotonic() - self.sent_at >= 0.2):
            self.send({"event": "lines", "lines": self.pending})
            self.pending = []
            self.sent_at = time.monotonic()


def classify(output, errors, cancelled):
    """Return (code, detail) describing why a phase failed."""
    if cancelled:
        return "cancelled", ""
    for code, pattern in FAILURES:
        for line in errors + output[-80:]:
            if pattern.search(line):
                detail = line
                if code == "conflict":
                    detail = next((l for l in errors + output[-80:] if re.search(r"are in conflict|exists in filesystem|breaks dependency|satisfy", l)), line)
                detail = re.sub(r"^(error:|sudo:|==> ERROR:|::)\s*", "", detail.strip(), flags=re.I)
                return code, re.sub(r"\.?\s*Remove \S+\? \[y/N\]$", "", detail)[:300]
    last = errors[-1] if errors else (output[-1] if output else "")
    return "unknown", re.sub(r"^error:\s*", "", last.strip())[:300]


class Messages:
    """Group consecutive lines from one source into a single notification."""

    def __init__(self, notify, lang, suffix):
        self.notify, self.lang, self.suffix = notify, lang, suffix
        self.source, self.level, self.lines = None, "info", []
        self.sent = 0
        self.skipped = 0

    def add(self, source, level, line):
        if source != self.source:
            self.flush()
            self.source = source
        if level == "warning":
            self.level = "warning"
        if line not in self.lines:
            self.lines.append(line)

    def flush(self):
        if not self.source or not self.lines:
            self.source, self.level, self.lines = None, "info", []
            return
        if self.sent >= MAX_MESSAGE_NOTIFICATIONS:
            self.skipped += 1
        else:
            body = self.lines[:MAX_MESSAGE_LINES]
            if len(self.lines) > MAX_MESSAGE_LINES:
                body.append("…")
            summary = text(self.lang, "warning" if self.level == "warning" else "message", source=self.source)
            self.notify(self.source, summary + self.suffix, "\n".join(body),
                        "normal", "dialog-warning" if self.level == "warning" else "system-software-update")
            self.sent += 1
        self.source, self.level, self.lines = None, "info", []


def send_notification(app, summary, body, urgency="normal", icon="system-software-update"):
    if not shutil.which("notify-send"):
        return
    try:
        subprocess.run(["notify-send", "-a", app, "-i", icon, "-u", urgency, summary, body],
                       stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=5)
    except (OSError, subprocess.TimeoutExpired):
        pass


def emit(event):
    try:
        sys.stdout.write(json.dumps(event, ensure_ascii=False) + "\n")
        sys.stdout.flush()
    except (BrokenPipeError, OSError, ValueError):
        pass


class PasswordBridge:
    """Answer askpass requests with a password that only travels through pipes and a private socket."""

    def __init__(self, selector, runtime):
        self.selector = selector
        self.directory = tempfile.mkdtemp(prefix="qs-upgrade-", dir=runtime)
        os.chmod(self.directory, 0o700)
        self.path = os.path.join(self.directory, "askpass.sock")
        self.server = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        self.server.bind(self.path)
        self.server.listen(4)
        self.server.setblocking(False)
        selector.register(self.server, selectors.EVENT_READ, self.accept)
        self.password = None
        self.asked = set()
        self.pending = None
        self.cancelled = False
        self.orphaned = False

    def accept(self, _key=None):
        try:
            connection, _ = self.server.accept()
        except BlockingIOError:
            return
        try:
            uid = struct_uid(connection)
            if uid is not None and uid != os.getuid():
                connection.close()
                return
            connection.settimeout(5)
            data = b""
            while not data.endswith(b"\n") and len(data) < 4096:
                chunk = connection.recv(4096)
                if not chunk:
                    break
                data += chunk
            request = json.loads(data or b"{}")
            sudo_pid = int(request.get("ppid", 0))
        except (OSError, ValueError, TypeError, AttributeError):
            connection.close()
            return
        retry = sudo_pid in self.asked
        if retry:
            # The same sudo asked again, so the last password was rejected.
            self.password = None
        self.asked.add(sudo_pid)
        if self.cancelled or self.orphaned:
            self.reply(connection, None)
        elif self.password is not None:
            self.reply(connection, self.password)
        else:
            if self.pending:
                self.reply(self.pending, None)
            self.pending = connection
            connection.setblocking(False)
            self.selector.register(connection, selectors.EVENT_READ, self.closed)
            emit({"event": "password", "retry": retry})

    def closed(self, key):
        # The askpass helper never writes after its request: readable means it exited (sudo timeout).
        try:
            if key.fileobj.recv(1):
                return
        except BlockingIOError:
            return
        except OSError:
            pass
        self.drop_pending()
        emit({"event": "password-closed"})

    def drop_pending(self):
        if self.pending:
            try:
                self.selector.unregister(self.pending)
            except (KeyError, ValueError):
                pass
            self.pending.close()
            self.pending = None

    def reply(self, connection, password):
        message = {"password": password} if password is not None else {"cancel": True}
        try:
            connection.setblocking(True)
            connection.sendall((json.dumps(message) + "\n").encode())
        except OSError:
            pass
        if connection is self.pending:
            self.drop_pending()
        else:
            connection.close()

    def answer(self, message):
        if message.get("cancel"):
            self.cancelled = True
            if self.pending:
                self.reply(self.pending, None)
            return
        password = message.get("password")
        if isinstance(password, str) and self.pending:
            self.password = password
            self.reply(self.pending, password)

    def orphan(self):
        """Quickshell went away: nobody can type a password any more."""
        self.orphaned = True
        if self.pending:
            self.reply(self.pending, None)

    def close(self):
        self.drop_pending()
        self.password = None
        try:
            self.selector.unregister(self.server)
        except (KeyError, ValueError):
            pass
        self.server.close()
        shutil.rmtree(self.directory, ignore_errors=True)


def struct_uid(connection):
    try:
        data = connection.getsockopt(socket.SOL_SOCKET, socket.SO_PEERCRED, struct.calcsize("3i"))
        return struct.unpack("3i", data)[1]
    except (OSError, AttributeError):
        return None


class LineReader:
    def __init__(self, handler):
        self.handler = handler
        self.buffer = b""

    def read(self, fd):
        try:
            data = os.read(fd, 65536)
        except BlockingIOError:
            return True
        except OSError:
            data = b""
        if not data:
            if self.buffer:
                self.handler(self.buffer.decode(errors="replace"))
                self.buffer = b""
            return False
        self.buffer += data
        *lines, self.buffer = re.split(rb"\r\n|\r|\n", self.buffer)
        for line in lines:
            self.handler(line.decode(errors="replace"))
        return True


def phases(simulate, helper):
    if simulate:
        fake = [sys.executable, os.path.abspath(__file__), "fake", simulate]
        return [("pacman", fake + ["pacman"]), ("aur", fake + ["aur"])]
    result = [("pacman", ["sudo", "-A", "pacman", "-Syu", "--noconfirm", "--color", "never"])]
    if helper:
        name = Path(helper).name
        command = [helper, "-Sua", "--noconfirm", "--sudoflags", "-A", "--color", "never"]
        if name == "yay":
            command += ["--answerclean", "None", "--answerdiff", "None", "--answeredit", "None"]
        elif name == "paru":
            command += ["--skipreview"]
        result.append(("aur", command))
    return result


def run_phase(command, tool, selector, messages, log, env, progress=None):
    parser = OutputParser(tool)
    output = []

    def line(raw):
        clean = ANSI.sub("", raw).rstrip()
        log.write(clean + "\n")
        if progress:
            progress.feed(clean)
        output.append(clean)
        del output[:-400]
        found = parser.feed(raw)
        if found:
            messages.add(*found)

    # SIGPIPE stays ignored in the child (restore_signals=False): if Quickshell
    # and this runner disappear, pacman gets EPIPE instead of dying mid-transaction.
    child = subprocess.Popen(command, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                             env=env, start_new_session=True, restore_signals=False)
    reader = LineReader(line)
    open_output = [True]

    def read_output(key):
        if not reader.read(key.fd):
            selector.unregister(key.fileobj)
            open_output[0] = False

    selector.register(child.stdout, selectors.EVENT_READ, read_output)
    # Password requests and Quickshell's answers are served while the phase runs.
    while open_output[0]:
        for key, _ in selector.select(timeout=0.5):
            key.data(key)
        if progress:
            progress.flush(force=False)
    code = child.wait()
    if progress:
        progress.flush()
    child.stdout.close()
    messages.flush()
    log.flush()
    return code, parser, output


def run(args):
    lang = "en" if args.lang.startswith("en") else "es"
    suffix = text(lang, "simulated") if args.simulate else ""
    cache = Path(os.environ.get("XDG_CACHE_HOME", str(Path.home() / ".cache"))) / "quickshell/arch-updates"
    cache.mkdir(parents=True, exist_ok=True)
    runtime = os.environ.get("XDG_RUNTIME_DIR") or tempfile.gettempdir()
    title = "Arch Linux"

    def finish(ok, summary, body, code, detail=""):
        send_notification(title, summary + suffix, body, "normal" if ok else "critical",
                          "system-software-update" if ok else "dialog-error")
        emit({"event": "done", "ok": ok, "code": code, "summary": summary + suffix, "detail": body})
        return 0 if ok else 1

    lock = (cache / "upgrade.lock").open("a")
    try:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError:
        return finish(False, text(lang, "failed"), text(lang, "busy"), "busy")

    # Keep going if Quickshell reloads: interrupting pacman would be worse.
    signal.signal(signal.SIGTERM, signal.SIG_IGN)
    signal.signal(signal.SIGHUP, signal.SIG_IGN)
    signal.signal(signal.SIGINT, signal.SIG_IGN)

    selector = selectors.DefaultSelector()
    bridge = PasswordBridge(selector, runtime)

    def answer(raw):
        try:
            message = json.loads(raw)
        except ValueError:
            return
        if isinstance(message, dict):
            bridge.answer(message)

    stdin_reader = LineReader(answer)

    def read_stdin(key):
        if not stdin_reader.read(key.fd):
            selector.unregister(key.fileobj)
            bridge.orphan()

    os.set_blocking(sys.stdin.fileno(), False)
    selector.register(sys.stdin, selectors.EVENT_READ, read_stdin)
    if not os.access(ASKPASS, os.X_OK):
        os.chmod(ASKPASS, 0o755)
    env = dict(os.environ, LC_ALL="C", LANG="C", SUDO_ASKPASS=str(ASKPASS),
               QS_UPGRADE_ASKPASS_SOCKET=bridge.path)
    if not args.simulate:
        env.pop("QS_UPGRADE_SIM_PASSWORD", None)
    messages = Messages(send_notification, lang, suffix)
    log_path = cache / "last-upgrade.log"
    changed = set()
    result = None
    helper = shutil.which("yay") or shutil.which("paru")
    progress = Progress()
    try:
        with open(os.open(log_path, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w") as log:
            log.write(time.strftime("%Y-%m-%d %H:%M:%S") + ("  (simulation)" if args.simulate else "") + "\n")
            for index, (phase, command) in enumerate(phases(args.simulate, helper)):
                tool = "pacman" if phase == "pacman" else (Path(helper).name if helper and not args.simulate else "yay")
                emit({"event": "phase", "phase": phase, "tool": tool})
                progress.phase()
                log.write("\n$ " + " ".join(command) + "\n")
                code, parser, output = run_phase(command, tool, selector, messages, log, env, progress)
                changed |= parser.changed
                if code != 0 or bridge.cancelled:
                    reason, detail = classify(output, parser.errors, bridge.cancelled)
                    result = (index, reason, detail)
                    break
    except OSError as error:
        result = (0, "unknown", str(error))
    finally:
        bridge.close()

    extra = [text(lang, "more", count=messages.skipped)] if messages.skipped else []
    if result is None:
        count = len(changed)
        body = text(lang, "ok.none") if not count else text(lang, "ok.one") if count == 1 else text(lang, "ok.count", count=count)
        return finish(True, text(lang, "ok"), "\n".join([body] + extra), "ok")
    index, reason, detail = result
    body = text(lang, reason, detail=detail or "—")
    if reason not in ("cancelled", "busy"):
        extra.append(text(lang, "log", path=str(log_path).replace(str(Path.home()), "~", 1)))
    summary = text(lang, "partial") if index > 0 and changed else text(lang, "failed")
    return finish(False, summary, "\n".join([body] + extra), reason, detail)


# --- Simulation -----------------------------------------------------------

FIXTURES = {
    ("ok", "pacman"): """SUDO
:: Synchronizing package databases...
 core downloading...
 extra downloading...
:: Starting full system upgrade...
resolving dependencies...
looking for conflicting packages...

Packages (3) dust-1.2.8-1  fd-10.5.2-1  linux-6.19.1.arch1-1

:: Proceed with installation? [Y/n]
checking keyring...
checking package integrity...
loading package files...
checking for file conflicts...
checking available disk space...
:: Processing package changes...
upgrading dust...
upgrading fd...
warning: /etc/fd/config installed as /etc/fd/config.pacnew
upgrading linux...
==> The new kernel takes effect after a reboot.
:: Running post-transaction hooks...
(1/3) Arming ConditionNeedsUpdate...
(2/3) Updating module dependencies...
(3/3) Updating linux initcpios...
==> Building image from preset: /etc/mkinitcpio.d/linux.preset: 'default'
==> WARNING: Possibly missing firmware for module: 'qla2xxx'
==> Image generation successful""",
    ("ok", "aur"): """:: Searching AUR for updates...
 -> Flagged Out Of Date AUR Packages:  ejemplo-git
:: 1 package to upgrade/install.
1  aur/ejemplo-bin  1.0-1 -> 1.1-1
==> Making package: ejemplo-bin 1.1-1 (Wed Nov 25 19:20:00 2026)
==> Retrieving sources...
  -> Downloading ejemplo-1.1.tar.gz...
==> WARNING: Skipping verification of source file PGP signatures.
==> Finished making: ejemplo-bin 1.1-1 (Wed Nov 25 19:20:04 2026)
SUDO
loading packages...
resolving dependencies...
looking for conflicting packages...
:: Processing package changes...
upgrading ejemplo-bin...
>>> Run 'ejemplo --migrate' once to move your old settings.
:: Running post-transaction hooks...
(1/1) Arming ConditionNeedsUpdate...""",
    ("conflict", "pacman"): """SUDO
:: Synchronizing package databases...
:: Starting full system upgrade...
resolving dependencies...
looking for conflicting packages...
:: ejemplo-git and ejemplo are in conflict. Remove ejemplo? [y/N]
error: unresolvable package conflicts detected
error: failed to prepare transaction (conflicting dependencies)
:: ejemplo-git and ejemplo are in conflict
EXIT 1""",
    ("network", "pacman"): """SUDO
:: Synchronizing package databases...
error: failed retrieving file 'core.db' from geo.mirror.pkgbuild.com : Could not resolve host: geo.mirror.pkgbuild.com
error: failed to synchronize all databases (download library error)
EXIT 1""",
}


def fake_sudo():
    expected = os.environ.get("QS_UPGRADE_SIM_PASSWORD", "prueba")
    for _ in range(3):
        result = subprocess.run([os.environ["SUDO_ASKPASS"], "[sudo] password: "], capture_output=True, text=True)
        if result.returncode != 0:
            print("sudo: no password was provided", flush=True)
            return False
        if result.stdout.rstrip("\n") == expected:
            return True
        print("Sorry, try again.", flush=True)
        time.sleep(0.5)
    print("sudo: 3 incorrect password attempts", flush=True)
    return False


def fake(scenario, phase):
    script = FIXTURES.get((scenario, phase)) or FIXTURES.get(("ok", phase), "")
    if scenario == "nopassword":
        script = script.replace("SUDO\n", "")
    for line in script.splitlines():
        if line == "SUDO":
            if not fake_sudo():
                return 1
        elif line.startswith("EXIT "):
            return int(line.split()[1])
        else:
            print(line, flush=True)
            time.sleep(0.12)
    return 0


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    sub = parser.add_subparsers(dest="action", required=True)
    start = sub.add_parser("run")
    start.add_argument("--lang", default="es")
    start.add_argument("--simulate", choices=["ok", "conflict", "network", "nopassword"])
    simulated = sub.add_parser("fake")
    simulated.add_argument("scenario")
    simulated.add_argument("phase")
    args = parser.parse_args()
    if args.action == "fake":
        return fake(args.scenario, args.phase)
    return run(args)


if __name__ == "__main__":
    sys.exit(main())
