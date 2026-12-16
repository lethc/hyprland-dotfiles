"""Protocol data and focus guards; does not connect to the user's session bus."""
import importlib.util
from pathlib import Path
from unittest import TestCase, main
from unittest.mock import Mock, patch
from gi.repository import GLib

spec = importlib.util.spec_from_file_location('global_menu', Path(__file__).parents[1] / 'scripts/global-menu.py')
menu = importlib.util.module_from_spec(spec)
spec.loader.exec_module(menu)


class GlobalMenuTests(TestCase):
    def test_layout_preserves_states_and_hides_invisible_entries(self):
        layout = (0, {}, [GLib.Variant('(ia{sv}av)', (1, {
            'label': GLib.Variant('s', '&Archivo'),
            'toggle-type': GLib.Variant('s', 'checkmark'),
            'toggle-state': GLib.Variant('i', 1),
            'enabled': GLib.Variant('b', False),
            'shortcut': GLib.Variant('aas', [['Control', 'S']]),
        }, [])), GLib.Variant('(ia{sv}av)', (2, {'visible': GLib.Variant('b', False)}, []))])
        root = menu.parse_layout(layout)
        self.assertEqual(len(root['children']), 1)
        item = root['children'][0]
        self.assertEqual(item['label'], 'Archivo')
        self.assertTrue(item['checked'])
        self.assertFalse(item['enabled'])
        self.assertEqual(item['shortcut'], 'Control+S')
        self.assertEqual(set(menu.index_items(root)), {0, 1})

    def test_separators_collapse_like_qmenu(self):
        def entry(ident, **props):
            variants = {key: GLib.Variant('s' if isinstance(value, str) else 'b', value) for key, value in props.items()}
            return GLib.Variant('(ia{sv}av)', (ident, variants, []))
        sep = lambda ident, **props: entry(ident, type='separator', **props)
        # Dolphin's Edit menu: the entries between its separators are hidden without a selection.
        edit = GLib.Variant('(ia{sv}av)', (1, {'label': GLib.Variant('s', '_Editar')}, [
            sep(2), entry(3, label='Deshacer'), sep(4), sep(5), entry(6, label='Hidden', visible=False), sep(7),
            sep(8, visible=False), sep(9), entry(10, label='Cortar'), sep(11), entry(12, label='Copiar'), sep(13), sep(14)]))
        root = menu.parse_layout((0, {}, [edit]))
        kinds = [(child['label'] or '-') for child in root['children'][0]['children']]
        self.assertEqual(kinds, ['Deshacer', '-', 'Cortar', '-', 'Copiar'])
        # Dropped separators are not addressable, kept ones are.
        self.assertEqual(sorted(menu.index_items(root)), [0, 1, 3, 4, 10, 11, 12])

    def test_mnemonics_preserve_escaped_literals(self):
        self.assertEqual(menu.clean_label('_File'), 'File')
        self.assertEqual(menu.clean_label('Save __copy__ && Exit'), 'Save _copy_ & Exit')

    def bridge(self):
        bridge = menu.Bridge.__new__(menu.Bridge)
        bridge.context = {'address': '0x123', 'pid': 42}
        bridge.token = 7
        bridge.endpoint = (':1.42', '/MenuBar/1')
        bridge.items = {1: {'id': 1, 'enabled': True, 'separator': False, 'submenu': False}}
        bridge.event = Mock()
        return bridge

    def test_old_menu_token_cannot_trigger(self):
        bridge = self.bridge()
        bridge.command({'action': 'trigger', 'address': '0x123', 'token': 6, 'id': 1})
        bridge.event.assert_not_called()

    def test_another_window_cannot_trigger(self):
        bridge = self.bridge()
        bridge.command({'action': 'trigger', 'address': '0x999', 'token': 7, 'id': 1})
        bridge.event.assert_not_called()

    @patch.object(menu.subprocess, 'check_output', return_value='{"address":"0x999","pid":42}')
    def test_new_compositor_focus_cannot_trigger_old_action(self, query):
        bridge = self.bridge()
        bridge.command({'action': 'trigger', 'address': '0x123', 'token': 7, 'id': 1})
        bridge.event.assert_not_called()

    @patch.object(menu.subprocess, 'check_output', return_value='{"address":"0x123","pid":42}')
    def test_action_requires_same_address_and_process(self, query):
        bridge = self.bridge()
        bridge.command({'action': 'trigger', 'address': '0x123', 'token': 7, 'id': 1})
        bridge.event.assert_called_once_with(1, 'clicked')

    def test_disabled_action_cannot_trigger(self):
        bridge = self.bridge()
        bridge.items[1]['enabled'] = False
        bridge.command({'action': 'trigger', 'address': '0x123', 'token': 7, 'id': 1})
        bridge.event.assert_not_called()

if __name__ == '__main__':
    main()
