"""Alt and Shift held together must both count, or ALT + SHIFT shortcuts never match."""
import ctypes as C
import ctypes.util
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[1]
LIBRARY = ctypes.util.find_library('xkbcommon')
LEFT_SHIFT, RIGHT_SHIFT, ALT = 50, 62, 64
SHIFT_AND_ALT = 1 | 8


class Names(C.Structure):
    _fields_ = [(name, C.c_char_p) for name in ('rules', 'model', 'layout', 'variant', 'options')]


@unittest.skipUnless(LIBRARY, 'libxkbcommon unavailable')
class KeyboardOptionsTests(unittest.TestCase):
    def held(self, options, keys):
        xkb = C.CDLL(LIBRARY)
        for name in ('xkb_context_new', 'xkb_keymap_new_from_names', 'xkb_state_new'):
            getattr(xkb, name).restype = C.c_void_p
        xkb.xkb_keymap_new_from_names.argtypes = [C.c_void_p, C.c_void_p, C.c_int]
        xkb.xkb_state_new.argtypes = [C.c_void_p]
        xkb.xkb_state_update_key.argtypes = [C.c_void_p, C.c_uint32, C.c_int]
        xkb.xkb_state_serialize_mods.argtypes = [C.c_void_p, C.c_int]
        names = Names(b'evdev', b'pc105', b'es', b'', options.encode())
        state = xkb.xkb_state_new(xkb.xkb_keymap_new_from_names(xkb.xkb_context_new(0), C.byref(names), 0))
        for key in keys:
            xkb.xkb_state_update_key(state, key, 1)
        return xkb.xkb_state_serialize_mods(state, 8)

    def test_alt_and_shift_in_any_order(self):
        options = re.search(r'^\s*kb_options = "([^"]*)"', (ROOT / 'hyprland.lua').read_text(), re.M)[1]
        for shift in (LEFT_SHIFT, RIGHT_SHIFT):
            for keys in ((ALT, shift), (shift, ALT)):
                with self.subTest(keys=keys):
                    self.assertEqual(self.held(options, keys), SHIFT_AND_ALT)
        # The option this replaced, to show the test would notice it.
        self.assertNotEqual(self.held('grp:alt_shift_toggle', (ALT, LEFT_SHIFT)), SHIFT_AND_ALT)


if __name__ == '__main__':
    unittest.main()
