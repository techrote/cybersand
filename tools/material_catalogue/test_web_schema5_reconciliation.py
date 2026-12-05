"""Negative controls on the exact Web source selection (no simulation claim)."""
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import compatibility as guard
import web_schema5_reconciliation as web

class WebSourceReconciliationTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.register = json.loads((guard.ROOT / web.REGISTER).read_text(encoding="utf-8"))

    def test_all_sources_match_frozen_selection(self):
        self.assertEqual(len(web.verify_inventory(guard.ROOT, guard.ROOT, guard)), 50)

    def test_source_drift_and_register_refresh_refused(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            register = root / web.REGISTER
            register.parent.mkdir(parents=True)
            register.write_bytes((guard.ROOT / web.REGISTER).read_bytes())
            for row in self.register["inputs"]:
                name = row["path"]
                p = root / name
                p.parent.mkdir(parents=True, exist_ok=True)
                p.write_bytes((guard.ROOT / name).read_bytes())
            self.assertEqual(len(web.verify_inventory(root, guard.ROOT, guard)), 50)
            for name in ("materials/catalogue/catalogue.json",
                         "native/include/cybersand/material_capabilities.hpp",
                         "native/src/world_pressure.inc", "godot/shaders/material_palette.gdshader"):
                p = root / name
                original = p.read_bytes()
                with self.subTest(path=name):
                    p.write_bytes(original + b"\n ")
                    with self.assertRaisesRegex(guard.CompatibilityError, "source-byte drift"):
                        web.verify_inventory(root, guard.ROOT, guard)
                    p.write_bytes(original)
            register.write_bytes(register.read_bytes() + b" ")
            with self.assertRaisesRegex(guard.CompatibilityError, "register changed"):
                web.verify_inventory(root, guard.ROOT, guard)

    def test_donor_failure_not_admitted(self):
        with patch.object(web, "authenticate_donor", side_effect=guard.CompatibilityError("original donor fails")):
            with self.assertRaisesRegex(guard.CompatibilityError, "original donor fails"):
                guard.check(guard.ROOT)
