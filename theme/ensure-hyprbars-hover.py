"""Build and load the individual-button hover fix against the running Hyprland."""
import fcntl
import getpass
import hashlib
import json
import os
from pathlib import Path
import re
import shlex
import subprocess
import tarfile
import tempfile


def run(*args):
    return subprocess.check_output(args, text=True, stderr=subprocess.STDOUT, timeout=180).strip()


def main():
    source = Path(__file__).with_name('hyprbars-hover')
    cache = Path(os.environ.get('XDG_CACHE_HOME', Path.home()/'.cache'))/'hyprbars-hover'
    cache.mkdir(parents=True, exist_ok=True)
    with (cache/'build.lock').open('w') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        version = run('hyprctl', 'version')
        runtime = re.search(r'commit ([0-9a-f]+)', version)
        include = Path(run('pkg-config', '--variable=includedir', 'hyprland') or run('pkg-config', '--variable=prefix', 'hyprland'))
        sdk = re.search(r'#define GIT_COMMIT_HASH\s+"([0-9a-f]+)"', (include/'hyprland/src/version.h').read_text())
        if not runtime or not sdk or runtime[1] != sdk[1]:
            raise RuntimeError('Hyprland y los headers no coinciden; se conserva el plugin cargado.')
        flags = shlex.split(run('pkg-config', '--cflags', 'hyprland', 'pixman-1', 'libdrm', 'libinput', 'libudev', 'wayland-server', 'xkbcommon'))
        fingerprint = hashlib.sha256((source/'source.tar.xz').read_bytes() + (source/'hover.patch').read_bytes() + version.encode() + repr(flags).encode()).hexdigest()[:16]
        library = cache/('hyprbars-'+fingerprint+'.so')
        if not library.exists():
            with tempfile.TemporaryDirectory(prefix='hyprbars-hover-') as temporary:
                stage = Path(temporary)
                with tarfile.open(source/'source.tar.xz') as package:
                    package.extractall(stage, filter='data')
                run('patch', '-d', str(stage), '-p1', '-i', str(source/'hover.patch'))
                run('g++', '-shared', '-fPIC', '-std=c++23', '-O2', '-fno-gnu-unique',
                    *flags, *(str(stage/'hyprbars'/name) for name in ('main.cpp', 'barDeco.cpp', 'BarPassElement.cpp')),
                    '-o', str(library.with_suffix('.new.so')))
                library.with_suffix('.new.so').replace(library)
        active = next((p for p in json.loads(run('hyprctl', '-j', 'plugin', 'list')) if p['name']=='hyprbars'), None)
        marker = cache/'loaded-path'
        previous = Path(marker.read_text()) if active and active['version']=='1.0-hover.1' and marker.exists() else Path('/var/cache/hyprpm')/getpass.getuser()/'hyprland-plugins/hyprbars.so'
        if active and active['version']=='1.0-hover.1' and previous==library:
            return
        if active:
            result = run('hyprctl', 'plugin', 'unload', str(previous))
            if result != 'ok':
                raise RuntimeError(result)
        try:
            result = run('hyprctl', 'plugin', 'load', str(library))
            if result != 'ok':
                raise RuntimeError(result)
        except Exception:
            if active:
                run('hyprctl', 'plugin', 'load', str(previous))
            raise
        marker.write_text(str(library))
        run('hyprctl', 'reload')


if __name__ == '__main__':
    main()
