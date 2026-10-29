"""Keep a verified active bridge usable during a compositor package update."""
import importlib.util
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('snap_bridge_loader', ROOT/'scripts/ensure-snap-bridge.py')
bridge = importlib.util.module_from_spec(spec)
spec.loader.exec_module(bridge)


class SnapBridgeLoaderTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        include = self.root/'include/hyprland/src'
        include.mkdir(parents=True)
        self.header = include/'version.h'
        self.header.write_text('#define GIT_COMMIT_HASH "bbbb"\n')
        (self.root/'snap-bridge.cpp').write_text('return {"quickshell-snap", "Drag/release and native window controls", "Local configuration", "1.8"};')
        for name in ['snap-drag-release.hpp', 'dock-minimize-bridge.hpp', 'dock-decoration-capture.hpp', 'hypr-bridge-compat.hpp']:
            (self.root/name).write_text('// mock build input\n')
        self.plugins = [{'name': 'quickshell-snap', 'version': '1.8'}]
        self.version = 'Hyprland 0.56.2 at commit aaaa\nLibraries: built against 1.0, system has 1.1\nVersion ABI string: aaaa_api_1'
        self.calls = []
        self.compile_error = False
        self.addCleanup(patch.stopall)
        patch.object(bridge, '__file__', str(self.root/'ensure-snap-bridge.py')).start()
        patch.dict(os.environ, {'XDG_CACHE_HOME': str(self.root/'cache')}).start()
        patch.object(bridge, 'run', side_effect=self.fake_run).start()

    def fake_run(self, *args):
        self.calls.append(args)
        if args == ('hyprctl', 'version'):
            return self.version
        if args == ('pkg-config', '--variable=includedir', 'hyprland'):
            return ''
        if args == ('pkg-config', '--variable=prefix', 'hyprland'):
            return str(self.root/'include')
        if args == ('pkg-config', '--cflags', 'hyprland'):
            return '-I/mock/include'
        if args == ('hyprctl', '-j', 'plugin', 'list'):
            return json.dumps(self.plugins)
        if args[0] == 'g++':
            if self.compile_error:
                raise subprocess.CalledProcessError(1, args, output='compiler diagnostic')
            Path(args[args.index('-o') + 1]).write_bytes(b'mock library')
            return ''
        if args[:3] in [('hyprctl', 'plugin', 'load'), ('hyprctl', 'plugin', 'unload')]:
            return 'ok'
        raise AssertionError(args)

    def test_upgraded_sdk_keeps_the_compatible_already_loaded_bridge(self):
        result = bridge.main()
        self.assertTrue(result['ok'])
        self.assertTrue(result['reusedLoadedBridge'])
        self.assertEqual(result['runtimeCommit'], 'aaaa')
        self.assertFalse(any(call[0] == 'g++' or 'unload' in call for call in self.calls))

    def test_wrong_bridge_version_or_missing_plugin_does_not_bypass_abi_guard(self):
        for plugins in [[], [{'name': 'quickshell-snap', 'version': '0.1'}]]:
            with self.subTest(plugins=plugins):
                self.plugins = plugins
                with self.assertRaisesRegex(RuntimeError, 'headers instalados'):
                    bridge.main()
        self.assertFalse(any(call[0] == 'g++' or 'unload' in call for call in self.calls))

    def test_library_package_text_does_not_invalidate_an_identical_runtime_abi(self):
        self.header.write_text('#define GIT_COMMIT_HASH "aaaa"\n')
        self.plugins = []
        self.assertTrue(bridge.main()['ok'])
        first_builds = sum(call[0] == 'g++' for call in self.calls)
        self.assertEqual(first_builds, 1)
        self.plugins = [{'name': 'quickshell-snap', 'version': '1.8'}]
        self.version = self.version.replace('system has 1.1', 'system has 1.2')
        self.assertTrue(bridge.main()['ok'])
        self.assertEqual(sum(call[0] == 'g++' for call in self.calls), first_builds)
        self.assertFalse(any('unload' in call for call in self.calls))

    def test_native_compatibility_header_changes_invalidate_the_cache(self):
        self.header.write_text('#define GIT_COMMIT_HASH "aaaa"\n')
        self.plugins = []
        bridge.main()
        self.plugins = [{'name': 'quickshell-snap', 'version': '1.8'}]
        (self.root/'hypr-bridge-compat.hpp').write_text('// updated adapter\n')
        bridge.main()
        self.assertEqual(sum(call[0] == 'g++' for call in self.calls), 2)
        self.assertEqual(sum('unload' in call for call in self.calls), 1)

    def test_failed_build_never_unloads_the_running_bridge(self):
        self.header.write_text('#define GIT_COMMIT_HASH "aaaa"\n')
        self.compile_error = True
        with self.assertRaises(subprocess.CalledProcessError) as result:
            bridge.main()
        self.assertEqual(result.exception.output, 'compiler diagnostic')
        self.assertFalse(any('unload' in call for call in self.calls))


if __name__ == '__main__':
    unittest.main()
