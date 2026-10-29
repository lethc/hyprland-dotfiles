import importlib.util
import unittest
from pathlib import Path

p = Path(__file__).resolve().parents[1] / "scripts" / "hypr-shortcuts.py"
spec = importlib.util.spec_from_file_location("shortcuts", p)
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)


class GuideTests(unittest.TestCase):
    def test_order_and_categories(self):
        rows = [
            {"description": "03 Espacios | Ir al 10", "key": "0", "modmask": 64},
            {"description": "01 Aplicaciones | Abrir", "key": "Return", "modmask": 68},
            {"description": "03 Espacios | Ir al 1", "key": "1", "modmask": 64},
        ]
        out = m.catalog(rows)
        self.assertEqual([g["category"] for g in out], ["Aplicaciones", "Espacios"])
        self.assertEqual(out[0]["items"][0]["shortcut"], "Super + Ctrl + Enter")
        self.assertEqual(
            [i["action"] for i in out[1]["items"]], ["Ir al 10", "Ir al 1"]
        )

    def test_external_physical_submap_and_mouse(self):
        out = m.catalog(
            [
                {
                    "description": "Other binding",
                    "keycode": 61,
                    "submap": "resize",
                    "modmask": 9,
                    "release": True,
                },
                {"key": "mouse:273", "modmask": 64},
            ]
        )
        self.assertEqual(out[0]["category"], "Otros atajos activos")
        self.assertEqual(
            out[0]["items"][0]["shortcut"],
            "Alt + Shift + Código físico 61 · modo resize · al soltar",
        )
        self.assertEqual(out[0]["items"][1]["shortcut"], "Super + Botón derecho")

    def test_missing_description_not_dropped(self):
        self.assertEqual(len(m.catalog([{}, {}])[0]["items"]), 2)

    def test_internal_modifier_observers_are_not_shortcuts(self):
        self.assertEqual(m.catalog([{"description":"quickshell-internal:control-modifier","key":"Control_L"}]),[])

    def test_empty(self):
        self.assertEqual(m.catalog([]), [])


if __name__ == "__main__":
    unittest.main()
