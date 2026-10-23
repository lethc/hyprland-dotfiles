"""GMenu semantics and app-specific activation; no desktop bus or user files."""
import importlib.util
from pathlib import Path
import tempfile
import sys
import subprocess
from unittest import TestCase, main
from unittest.mock import Mock, patch

from gi.repository import Gio, GLib

SCRIPTS = Path(__file__).parents[1] / 'scripts'
def load(name, filename):
    spec = importlib.util.spec_from_file_location(name, SCRIPTS / filename)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module

gtk = load('gtk_menu', 'global_menu_gtk.py')
configuration = load('gtk_config', 'gtk_global_config.py')
launcher = load('gtk_launch', 'gtk-global-menu.py')
bridge_module = load('menu_bridge', 'global-menu.py')


class GtkMenuTests(TestCase):
    def model(self):
        group = Gio.SimpleActionGroup()
        toggle = Gio.SimpleAction.new_stateful('grid', None, GLib.Variant('b', True))
        string = Gio.SimpleAction.new('open', GLib.VariantType.new('s'))
        disabled = Gio.SimpleAction.new('disabled', None)
        disabled.set_enabled(False)
        for action in [toggle, string, disabled]:
            group.add_action(action)
        menu = gtk.GtkMenu.__new__(gtk.GtkMenu)
        menu.closed = False
        menu.changed = Mock()
        menu.handlers = []
        menu.models = set()
        menu.groups = {'win': group}
        menu.ids = {}
        menu.actions = {}
        menu.next_id = 1
        menu.model = Gio.Menu()
        return menu, group, toggle, string

    def test_sections_state_literal_ampersand_and_missing_actions(self):
        menu, _, _, _ = self.model()
        first, second = Gio.Menu(), Gio.Menu()
        first.append('_Grid & guides', 'win.grid')
        second.append('Unavailable', 'win.absent')
        menu.model.append_section(None, first)
        menu.model.append_section(None, second)
        items = menu.tree()['children']
        self.assertEqual([x['label'] for x in items], ['Grid & guides', '', 'Unavailable'])
        self.assertTrue(items[0]['checked'])
        self.assertEqual(items[0]['toggle'], 'checkmark')
        self.assertTrue(items[1]['separator'])
        self.assertFalse(items[2]['enabled'])
        menu.close()

    def test_typed_target_and_replaced_action_identity(self):
        menu, group, _, action = self.model()
        seen = []
        action.connect('activate', lambda _, target: seen.append(target.unpack()))
        item = Gio.MenuItem.new('Open', None)
        item.set_action_and_target_value('win.open', GLib.Variant('s', 'a file.svg'))
        menu.model.append_item(item)
        original = menu.tree()['children'][0]['id']
        menu.request('trigger', original)
        self.assertEqual(seen, ['a file.svg'])
        menu.model.remove(0)
        menu.model.append('Disabled', 'win.disabled')
        replacement = menu.tree()['children'][0]['id']
        self.assertNotEqual(original, replacement)
        menu.request('trigger', original)
        self.assertEqual(seen, ['a file.svg'])
        menu.close()

    def test_disabled_and_wrong_parameter_cannot_activate(self):
        menu, group, _, action = self.model()
        called = Mock()
        action.connect('activate', called)
        # Missing string target must not invoke a parameterized action.
        menu.model.append('Open', 'win.open')
        menu.request('trigger', menu.tree()['children'][0]['id'])
        called.assert_not_called()
        action.set_enabled(False)
        item = Gio.MenuItem.new('Open', None)
        item.set_action_and_target_value('win.open', GLib.Variant('s', 'test'))
        menu.model.append_item(item)
        menu.request('trigger', menu.tree()['children'][1]['id'])
        called.assert_not_called()
        menu.close()

    def test_submenu_action_tracks_open_close(self):
        menu, group, state, _ = self.model()
        child = Gio.Menu()
        child.append('Child', 'win.disabled')
        item = Gio.MenuItem.new_submenu('Dynamic', child)
        item.set_attribute_value('submenu-action', GLib.Variant('s', 'win.grid'))
        menu.model.append_item(item)
        ident = menu.tree()['children'][0]['id']
        menu.request('close', ident)
        self.assertFalse(state.get_state().get_boolean())
        menu.request('open', ident)
        self.assertTrue(state.get_state().get_boolean())
        menu.close()

    def test_shared_menubar_with_two_window_action_groups_is_refused(self):
        nodes = {'/org/test/App': '<node><interface name="org.gtk.Actions"/><node name="window"/><node name="menus"/></node>',
                 '/org/test/App/window': '<node><node name="1"/><node name="2"/></node>',
                 '/org/test/App/window/1': '<node><interface name="org.gtk.Actions"/></node>',
                 '/org/test/App/window/2': '<node><interface name="org.gtk.Actions"/></node>',
                 '/org/test/App/menus': '<node><node name="menubar"/></node>',
                 '/org/test/App/menus/menubar': '<node><interface name="org.gtk.Menus"/></node>'}
        calls = []
        def sync(service, path, interface, method, args=None):
            if method == 'GetNameOwner':
                return (':1.42',)
            calls.append(service)
            return (nodes.get(path, '<node/>'),)
        with self.assertRaisesRegex(ValueError, 'varias ventanas'):
            gtk.find_endpoints(sync, [':1.42'], ['org.test.App'])
        self.assertEqual(set(calls), {':1.42'})

    @patch.object(bridge_module.subprocess, 'check_output', return_value='{"address":"0x999","pid":42}')
    def test_focus_guard_also_blocks_gtk_actions(self, _):
        bridge = bridge_module.Bridge.__new__(bridge_module.Bridge)
        bridge.context = dict(address='0x123', pid=42)
        bridge.token = 7
        bridge.endpoint = (':1.42', '/menus/menubar', 'gtk', '', '', '')
        bridge.items = {1: dict(id=1, enabled=True, separator=False, submenu=False)}
        bridge.gtk_menu = Mock()
        bridge.command(dict(action='trigger', token=7, address='0x123', id=1))
        bridge.gtk_menu.request.assert_not_called()


class GtkEndpointTests(TestCase):
    def endpoint(self, path):
        return (':1.42', path, 'gtk', '', '', '')

    def probe(self, responses):
        bus = Mock()
        def call(owner, path, interface, method, *args):
            self.assertEqual(owner, ':1.42')
            self.assertEqual(interface, gtk.MENUS)
            self.assertEqual(method, 'Start')
            response = responses[path]
            if isinstance(response, Exception):
                raise response
            return GLib.Variant('(a(uuaa{sv}))', (response,))
        bus.call_sync.side_effect = call
        return bus

    @patch.object(Gio, 'dbus_address_get_for_bus_sync', return_value='unix:test')
    @patch.object(Gio.DBusConnection, 'new_for_address_sync')
    def test_auxiliary_empty_exports_do_not_hide_the_main_menu(self, connect, _):
        main, empty = self.endpoint('/main'), self.endpoint('/empty')
        bus = self.probe({'/main': [(0, 0, [{'label': GLib.Variant('s', 'File')}])], '/empty': []})
        connect.return_value = bus
        self.assertEqual(gtk.nonempty_endpoints({main, empty}), {main})
        bus.close_sync.assert_called_once_with(None)

    @patch.object(Gio, 'dbus_address_get_for_bus_sync', return_value='unix:test')
    @patch.object(Gio.DBusConnection, 'new_for_address_sync')
    def test_two_real_menus_remain_ambiguous(self, connect, _):
        first, second = self.endpoint('/first'), self.endpoint('/second')
        items = [(0, 0, [{'label': GLib.Variant('s', 'File')}])]
        connect.return_value = self.probe({'/first': items, '/second': items})
        self.assertEqual(gtk.nonempty_endpoints({first, second}), {first, second})

    @patch.object(Gio, 'dbus_address_get_for_bus_sync', return_value='unix:test')
    @patch.object(Gio.DBusConnection, 'new_for_address_sync')
    def test_unreadable_menu_cannot_make_a_different_menu_look_unambiguous(self, connect, _):
        known, unknown = self.endpoint('/known'), self.endpoint('/unknown')
        items = [(0, 0, [{'label': GLib.Variant('s', 'File')}])]
        connect.return_value = self.probe({'/known': items, '/unknown': GLib.Error('timeout')})
        self.assertEqual(gtk.nonempty_endpoints({known, unknown}), {known, unknown})


class GlobalActivationTests(TestCase):
    def test_module_setting_preserves_theme_and_other_modules(self):
        original = '[Settings]\ngtk-theme-name=@GTK_THEME@\ngtk-modules=colorreload-gtk-module\ngtk-font-name=Custom 11\n'
        enabled = configuration.modules_setting(original, Path('/private/module.so'))
        self.assertIn('gtk-modules=colorreload-gtk-module:/private/module.so', enabled)
        self.assertIn('gtk-theme-name=@GTK_THEME@', enabled)
        self.assertEqual(configuration.modules_setting(enabled, Path('/private/module.so')), enabled)
        self.assertEqual(configuration.modules_setting(enabled, Path('/private/module.so'), False), original)

    def test_global_setting_is_inserted_in_correct_ini_section_and_gtk2_quoted(self):
        text = '[Settings]\ngtk-font-name=Custom\n[Other]\nvalue=1\n'
        result = configuration.modules_setting(text, Path('/a/module.so'))
        self.assertTrue(result.startswith('[Settings]\ngtk-modules=/a/module.so\n'))
        result = configuration.modules_setting('gtk-modules="canberra-gtk-module"\n', Path('/a/module.so'), gtk2=True)
        self.assertEqual(result, 'gtk-modules="canberra-gtk-module:/a/module.so"\n')

    def test_non_unique_gtk_application_and_legacy_x11_paths(self):
        nodes = {'/': '<node><node name="org"/></node>',
                 '/org': '<node><node name="test"/></node>',
                 '/org/test': '<node><node name="App"/></node>',
                 '/org/test/App': '<node><interface name="org.gtk.Application"/><interface name="org.gtk.Actions"/><node name="menus"/></node>',
                 '/org/test/App/menus': '<node><node name="menubar"/></node>',
                 '/org/test/App/menus/menubar': '<node><interface name="org.gtk.Menus"/></node>',
                 '/org/appmenu/gtk/window': '<node><node name="12345"/><node name="StatusNotifier"/></node>',
                 '/org/appmenu/gtk/window/12345': '<node><interface name="org.gtk.Menus"/><interface name="org.gtk.Actions"/></node>'}
        calls = []
        def sync(owner, path, *_):
            calls.append((owner, path))
            return (nodes.get(path, '<node/>'),)
        endpoints = gtk.find_endpoints(sync, [':1.42'], [])
        self.assertEqual({e[1] for e in endpoints}, {'/org/test/App/menus/menubar', '/org/appmenu/gtk/window/12345'})
        self.assertEqual({o for o, _ in calls}, {':1.42'})
        self.assertNotIn((':1.42', '/org/appmenu/gtk/window/StatusNotifier'), calls)


class LauncherTests(TestCase):
    def test_visibility_configuration_removes_duplicate_menus_without_changing_wayland(self):
        with tempfile.TemporaryDirectory() as directory:
            runtime = Path(directory)
            schemas = runtime/'share/glib-2.0/schemas'
            schemas.mkdir(parents=True)
            (schemas/'test.gschema.xml').write_text("""<schemalist>
              <schema id="org.appmenu.gtk-module" path="/org/appmenu/gtk-module/">
                <key name="always-show-inner-menu" type="b"><default>true</default></key>
                <key name="run-on-wayland" type="b"><default>true</default></key>
              </schema></schemalist>""")
            subprocess.run(['glib-compile-schemas', str(schemas)], check=True)
            source = Gio.SettingsSchemaSource.new_from_directory(str(schemas), None, False)
            settings = Gio.Settings.new_full(source.lookup('org.appmenu.gtk-module', False), Gio.memory_settings_backend_new(), None)
            self.assertTrue(settings.get_boolean('always-show-inner-menu'))
            with patch.object(launcher, 'runtime', return_value=(runtime/'module.so', runtime)), patch.object(Gio.Settings, 'new_full', return_value=settings):
                launcher.configure_menu_visibility()
                launcher.configure_menu_visibility()
            self.assertFalse(settings.get_boolean('always-show-inner-menu'))
            self.assertTrue(settings.get_boolean('run-on-wayland'))

    def test_exporter_environment_is_local_and_preserves_existing_modules(self):
        original = dict(GTK_MODULES='canberra-gtk-module', LD_LIBRARY_PATH='/custom/lib', GDK_BACKEND='wayland')
        with patch.object(launcher, 'runtime', return_value=(Path('/runtime/module.so'), Path('/runtime'))):
            result = launcher.environment(original)
        self.assertEqual(original['GTK_MODULES'], 'canberra-gtk-module')
        self.assertEqual(result['GTK_MODULES'], 'canberra-gtk-module:/runtime/module.so')
        self.assertEqual(result['GDK_BACKEND'], 'wayland')
        self.assertEqual(result['LD_LIBRARY_PATH'], '/runtime/usr/lib:/custom/lib')
        self.assertNotIn('QT_QPA_PLATFORMTHEME', result)

    def test_entry_preserves_field_codes_actions_and_restores_user_override(self):
        with tempfile.TemporaryDirectory() as directory:
            base = Path(directory)
            apps, backups = base/'applications', base/'backups'
            apps.mkdir()
            path = apps/'org.test.App.desktop'
            original = '[Desktop Entry]\nType=Application\nName=Test\nDBusActivatable=true\nExec=inkscape %F\nActions=new;\n\n[Desktop Action new]\nName=New\nExec=inkscape --new-window\n'
            path.write_text(original)
            with patch.multiple(launcher, APPLICATIONS=apps, BACKUPS=backups), patch.object(launcher, 'runtime', return_value=(Path('/module.so'), None)), patch.object(launcher, 'configure_menu_visibility'), patch.object(launcher, 'source_entry', return_value=path):
                launcher.enable(path.name)
                text = path.read_text()
                self.assertIn('launch -- inkscape %F', text)
                self.assertIn('launch -- inkscape --new-window', text)
                self.assertIn('DBusActivatable=false', text)
                launcher.enable(path.name)
                launcher.disable(path.name)
                self.assertEqual(path.read_text(), original)

    def test_global_activation_roundtrip_preserves_theme_edits_and_other_modules(self):
        with tempfile.TemporaryDirectory() as directory:
            base = Path(directory)
            home, config, runtime = base/'home', base/'config', base/'runtime'
            home.mkdir();config.mkdir()
            settings = config/'gtk-3.0/settings.ini'
            settings.parent.mkdir()
            settings.write_text('[Settings]\ngtk-modules=colorreload-gtk-module\ngtk-font-name=Before\n')
            for version in ('2', '3'):
                module = runtime/f'lib/gtk-{version}.0/modules/libappmenu-gtk-module.so'
                module.parent.mkdir(parents=True);module.touch()
            with patch.multiple(launcher, ROOT=base/'quickshell', GLOBAL_RUNTIME=runtime, BACKUPS=base/'backups'), patch.object(launcher, 'configure_menu_visibility'), patch.object(Path, 'home', return_value=home), patch.dict(launcher.os.environ, {'XDG_CONFIG_HOME': str(config), 'GTK3_MODULES': 'other-gtk3-module'}), patch.dict(sys.modules, {'gtk_global_config': configuration}):
                launcher.configure_global()
                env = config/'environment.d/80-quickshell-gtk-menu.conf'
                self.assertIn('other-gtk3-module:', env.read_text())
                self.assertNotIn('LD_LIBRARY_PATH', env.read_text())
                settings.write_text(settings.read_text().replace('Before', 'User edit'))
                launcher.configure_global(False)
                self.assertFalse(env.exists())
                self.assertEqual(settings.read_text(), '[Settings]\ngtk-modules=colorreload-gtk-module\ngtk-font-name=User edit\n')

    def test_native_inkscape_does_not_inject_a_second_exporter(self):
        with patch.object(launcher, 'source_entry'), patch.object(launcher, 'runtime') as runtime:
            launcher.enable('org.inkscape.Inkscape.desktop')
        runtime.assert_not_called()

    def test_disable_does_not_clobber_subsequent_user_changes(self):
        with tempfile.TemporaryDirectory() as directory:
            base = Path(directory)
            apps, backups = base/'applications', base/'backups'
            apps.mkdir();backups.mkdir()
            path = apps/'app.desktop'
            path.write_text('user changes')
            (backups/'app.desktop.json').write_text('{"enabledHash":"different"}')
            with patch.multiple(launcher, APPLICATIONS=apps, BACKUPS=backups):
                with self.assertRaisesRegex(RuntimeError, 'se modificó'):
                    launcher.disable('app.desktop')
            self.assertEqual(path.read_text(), 'user changes')


if __name__ == '__main__':
    main()
