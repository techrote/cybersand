import json
import tempfile
import unittest
import zipfile
from pathlib import Path
import replay

class Guards(unittest.TestCase):
    def test_paths(self):
        for path in ("../escape", "/root", "C:drive", "a\\b", "NUL.txt", "a/COM1", "a/trailing.", "a/space ", "a//b"):
            with self.subTest(path=path), self.assertRaises(ValueError):
                replay.local_name(path)
        self.assertEqual(str(replay.local_name("godot/tests/test_example.gd")), "godot/tests/test_example.gd")

    def test_duplicate_case_and_parent(self):
        for names in (("a", "A"), ("a", "a/b")):
            with tempfile.TemporaryDirectory() as td:
                z = Path(td) / "x.zip"
                with zipfile.ZipFile(z, "w") as bundle:
                    for n in names:
                        bundle.writestr(n, b"x")
                with zipfile.ZipFile(z) as bundle, self.assertRaises(ValueError):
                    replay.inventory(bundle, 100)

    def test_strict_receipt_and_terminal(self):
        for raw in ('{"ok":true,"ok":false}', '{"x":NaN}'):
            with self.assertRaises(ValueError):
                replay.strict_json(raw)
        for log in ('MARK {"ok":false}', 'MARK {"ok":true}\nMARK {"ok":true}', 'missing'):
            with self.assertRaises(ValueError):
                replay.terminal(log, "MARK")
        self.assertEqual(replay.terminal('MARK {"ok":true}', "MARK"), {"ok":True})

if __name__ == "__main__":
    unittest.main()
