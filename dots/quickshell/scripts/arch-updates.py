"""Read-only Arch/AUR update checks, isolated sync database and bounded caching."""
import argparse
import concurrent.futures
import fcntl
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import time

VERSION = 1
TTL = 1800
LINE = re.compile(r"^(\S+)\s+(\S+)\s+->\s+(\S+)(?:\s.*)?$")


def parse_updates(text, source):
    packages = {}
    for line in text.splitlines():
        if not line.strip():
            continue
        match = LINE.fullmatch(line.strip())
        if not match:
            raise ValueError("Respuesta de paquetes no válida")
        name, old, new = match.groups()
        packages[name] = dict(name=name, oldVersion=old, newVersion=new, source=source)
    return sorted(packages.values(), key=lambda item: item["name"])


def check_source(source, command, env, previous, now):
    try:
        if not command:
            if source == "aur":
                return dict(available=False, updates=[], error="", lastSuccess=0)
            raise ValueError("Falta checkupdates (pacman-contrib)")
        result = subprocess.run(command, env=env, capture_output=True, text=True, timeout=90)
        if source == "repo" and result.returncode == 2:
            updates = []
        elif (source == "aur" and Path(command[0]).name == "yay"
              and result.returncode == 1 and not result.stdout.strip() and not result.stderr.strip()):
            # yay's printUpdateList returns an empty error for an empty upgrade
            # graph. Only this quiet exit means no updates; diagnostics, other
            # helpers and other exit codes must still preserve real failures.
            updates = []
        elif result.returncode == 0:
            updates = parse_updates(result.stdout, source)
        else:
            raise ValueError(result.stderr.strip()[:500] or "La consulta terminó con un error")
        return dict(available=True, updates=updates, error="", lastSuccess=now)
    except (OSError, subprocess.TimeoutExpired, ValueError) as error:
        return dict(available=True, updates=previous.get("updates", []),
                    error=str(error), lastSuccess=previous.get("lastSuccess", 0))


def read_cache(path):
    try:
        data = json.loads(path.read_text())
        if data.get("version") != VERSION or not isinstance(data.get("sources"), dict):
            return {}
        if type(data.get("checkedAt")) is not int or not isinstance(data.get("error", ""), str):
            return {}
        for source, result in data["sources"].items():
            if source not in ("repo", "aur") or not isinstance(result, dict):
                return {}
            if not isinstance(result.get("updates"), list) or type(result.get("lastSuccess")) is not int or not isinstance(result.get("error"), str):
                return {}
            for package in result["updates"]:
                if not isinstance(package, dict) or package.get("source") != source or not all(isinstance(package.get(key), str) for key in ("name", "oldVersion", "newVersion")):
                    return {}
        return data
    except (OSError, ValueError, AttributeError):
        pass
    return {}


def database_stamp():
    try:
        return Path("/var/lib/pacman/local").stat().st_mtime_ns
    except OSError:
        return 0


def collect(cache_dir, force=False):
    cache_dir.mkdir(parents=True, exist_ok=True)
    path = cache_dir / "updates.json"
    cached = read_cache(path)
    now = int(time.time())
    stamp = database_stamp()
    age = now - cached.get("checkedAt", 0)
    ttl = 60 if any(s.get("error") for s in cached.get("sources", {}).values()) else TTL
    if not force and cached and cached.get("databaseStamp") == stamp and 0 <= age < ttl:
        return cached
    with (cache_dir / "check.lock").open("a") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            if cached:
                return cached
            return dict(version=VERSION, sources={}, checkedAt=0,
                        error="Hay otra comprobación en curso")
        env = dict(os.environ, LC_ALL="C", CHECKUPDATES_DB=str(cache_dir / "checkupdates-db"))
        # Never use pacman -Sy or an AUR install/sync action here.
        helper = shutil.which("yay") or shutil.which("paru")
        commands = {"repo": ["checkupdates", "--nocolor"] if shutil.which("checkupdates") else None,
                    "aur": [helper, "-Qua", "--color", "never"] if helper else None}
        with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
            futures = {source: pool.submit(check_source, source, cmd, env,
                       cached.get("sources", {}).get(source, {}), now)
                       for source, cmd in commands.items()}
            sources = {source: future.result() for source, future in futures.items()}
        data = dict(version=VERSION, sources=sources, checkedAt=now, databaseStamp=stamp,
                    aurHelper=Path(helper).name if helper else "", error="")
        temporary = path.with_suffix(".tmp")
        temporary.write_text(json.dumps(data, ensure_ascii=False))
        temporary.replace(path)
        return data


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--refresh", action="store_true")
    args = parser.parse_args()
    cache = Path(os.environ.get("XDG_CACHE_HOME", str(Path.home() / ".cache"))) / "quickshell/arch-updates"
    try:
        data = collect(cache, args.refresh)
    except (OSError, ValueError) as error:
        data = dict(version=VERSION, sources={}, checkedAt=0, error=str(error))
    print(json.dumps(data, ensure_ascii=False))


if __name__ == "__main__":
    main()
