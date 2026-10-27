"""Build a version-checked drag/release bridge against the installed SDK."""
import fcntl
import hashlib
import json
import os
from pathlib import Path
import shlex
import subprocess


def run(*args):
    return subprocess.check_output(args, text=True, stderr=subprocess.STDOUT, timeout=60).strip()


def main():
    source = Path(__file__).with_name('snap-bridge.cpp')
    cache = Path(os.environ.get('XDG_CACHE_HOME', str(Path.home()/'.cache'))) / 'quickshell/snap'
    cache.mkdir(parents=True, exist_ok=True)
    with (cache/'build.lock').open('w') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        flags = ['-fno-gnu-unique', *shlex.split(run('pkg-config', '--cflags', 'hyprland'))]
        sources = [source, source.with_name('snap-drag-release.hpp'), source.with_name('dock-minimize-bridge.hpp'), source.with_name('dock-decoration-capture.hpp')]
        fingerprint = hashlib.sha256(b''.join(path.read_bytes() for path in sources) + run('hyprctl', 'version').encode() + repr(flags).encode()).hexdigest()
        library = cache/('snap-bridge-' + fingerprint[:16] + '.so')
        loaded_path = cache/'loaded-path'
        previous = Path(loaded_path.read_text()) if loaded_path.exists() else cache/'snap-bridge.so'
        stamp = cache/'build.sha256'
        changed = not library.exists() or not stamp.exists() or stamp.read_text() != fingerprint
        plugins = json.loads(run('hyprctl', '-j', 'plugin', 'list'))
        loaded = any(p.get('name') == 'quickshell-snap' for p in plugins)
        if changed:
            temporary = cache/'snap-bridge.new.so'
            run('g++', '-std=c++26', '-shared', '-fPIC', '-O2', str(source), '-o', str(temporary), *flags)
            if loaded:
                run('hyprctl', 'plugin', 'unload', str(previous))
                loaded = False
            temporary.replace(library)
            stamp.write_text(fingerprint)
        if loaded and previous != library:
            run('hyprctl', 'plugin', 'unload', str(previous))
            loaded = False
        if not loaded:
            result = run('hyprctl', 'plugin', 'load', str(library))
            if result != 'ok':
                raise RuntimeError(result)
            loaded_path.write_text(str(library))
    return {'ok': True}


if __name__ == '__main__':
    try:
        result = main()
    except Exception as error:
        result = {'ok': False, 'error': str(error)}
    print(json.dumps(result))
