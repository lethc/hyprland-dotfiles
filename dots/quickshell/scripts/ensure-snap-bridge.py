"""Build a version-checked drag/release bridge against the installed SDK."""
import fcntl
import hashlib
import json
import os
import re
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
        version = run('hyprctl', 'version')
        runtime = re.search(r'commit ([0-9a-f]+)', version)
        include = Path(run('pkg-config', '--variable=includedir', 'hyprland')
                       or run('pkg-config', '--variable=prefix', 'hyprland'))
        sdk = re.search(r'#define GIT_COMMIT_HASH\s+"([0-9a-f]+)"', (include/'hyprland/src/version.h').read_text())
        if not runtime or not sdk:
            raise RuntimeError('No se pudo comprobar la versión de Hyprland y sus headers.')
        plugins = json.loads(run('hyprctl', '-j', 'plugin', 'list'))
        active = next((p for p in plugins if p.get('name') == 'quickshell-snap'), None)
        bridge_version = re.search(r'return\s*\{\s*"quickshell-snap",[^;]+,\s*"([^"]+)"\s*\};', source.read_text())
        if runtime[1] != sdk[1]:
            # Package updates replace the SDK before the compositor is restarted.
            # A bridge already accepted by this compositor remains ABI-compatible;
            # never rebuild/unload it using headers for a different executable.
            if active and bridge_version and active.get('version') == bridge_version[1]:
                return {'ok': True, 'reusedLoadedBridge': True,
                        'runtimeCommit': runtime[1], 'sdkCommit': sdk[1]}
            raise RuntimeError('Los headers instalados no corresponden a Hyprland en ejecución. '
                               'No hay un puente Snap compatible cargado; se necesitan headers '
                               'de la misma versión que la sesión.')
        flags = ['-fno-gnu-unique', *shlex.split(run('pkg-config', '--cflags', 'hyprland'))]
        sources = [source, source.with_name('snap-drag-release.hpp'), source.with_name('dock-minimize-bridge.hpp'), source.with_name('dock-decoration-capture.hpp'), source.with_name('hypr-bridge-compat.hpp')]
        abi = re.search(r'Version ABI string: (\S+)', version)
        identity = abi[1] if abi else runtime[1]
        fingerprint = hashlib.sha256(b''.join(path.read_bytes() for path in sources) + identity.encode() + sdk[1].encode() + repr(flags).encode()).hexdigest()
        library = cache/('snap-bridge-' + fingerprint[:16] + '.so')
        loaded_path = cache/'loaded-path'
        previous = Path(loaded_path.read_text()) if loaded_path.exists() else cache/'snap-bridge.so'
        stamp = cache/'build.sha256'
        changed = not library.exists() or not stamp.exists() or stamp.read_text() != fingerprint
        loaded = active is not None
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
    except subprocess.CalledProcessError as error:
        result = {'ok': False, 'error': (error.output or str(error))[-6000:]}
    except Exception as error:
        result = {'ok': False, 'error': str(error)}
    print(json.dumps(result))
