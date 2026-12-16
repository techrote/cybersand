"""Source-bound shell installation and refusal controls; no native execution claim."""
from __future__ import annotations

import importlib.util
import hashlib
import json
from pathlib import Path
import re
import tempfile
import unittest


SPEC = importlib.util.spec_from_file_location("browser_shell", Path(__file__).with_name("browser_shell.py"))
assert SPEC and SPEC.loader
shell = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(shell)


class BrowserShellTests(unittest.TestCase):
    def identity(self, **changes):
        result = {"profile": "compat", "source_commit": "a" * 40, "source_tree": "b" * 40,
                  "has_local_changes": False, "application_inputs_sha256": "c" * 64,
                  "water_runtime": {"sha256": "d" * 64}, "godot": "4.7.stable.official.test"}
        result.update(changes)
        return result

    def fixture(self, directory: Path):
        original = ('<!doctype html><html><head><title>CyberSand</title></head><body>'
                    '<canvas id="canvas" width="1280" height="800"></canvas>'
                    '<script>const GODOT_CONFIG={canvasResizePolicy:2};\n'
                    'const engine = new Engine(GODOT_CONFIG);</script></body></html>')
        (directory / "index.html").write_text(original, encoding="utf-8")
        return original

    def test_install_preserves_engine_config_and_binds_exact_native_identity(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            original = self.fixture(root)
            receipt = shell.install_browser_shell(root, self.identity())
            html = (root / "index.html").read_text(encoding="utf-8")
            self.assertIn('const GODOT_CONFIG={canvasResizePolicy:2}', html)
            self.assertIn('<canvas id="canvas" width="1280" height="800">', html)
            self.assertLess(html.index("CyberSandBrowserIdentity"), html.index("new Engine("))
            public = json.loads(re.search(r"Object\.freeze\((\{[^\n]+\})\)", html).group(1))
            self.assertEqual(public["native_sha256"], "d" * 64)
            self.assertEqual(public["source_commit"], "a" * 40)
            self.assertFalse(public["source_dirty"])
            self.assertFalse(receipt["service_worker"])
            script = html.split("/* CYBERSAND_STARTUP_BEGIN */\n")[1].split("\n/* CYBERSAND_STARTUP_END */")[0]
            self.assertEqual(script, (shell.SHELL_ROOT / "browser_startup.js").read_text(encoding="utf-8"))
            self.assertEqual(receipt["inputs"]["browser_startup.js"],
                             hashlib.sha256(script.encode("utf-8")).hexdigest())
            self.assertLess(html.index("new Engine("), html.index("/* CYBERSAND_STARTUP_BEGIN */"))
            for asset in receipt["assets"]:
                self.assertTrue((root / asset).is_file())
                self.assertIn(asset, html)
            for source, asset in shell.ASSETS.items():
                digest = hashlib.sha256((root / asset).read_bytes()).hexdigest()
                self.assertEqual(receipt["inputs"][source], digest)
                self.assertIn(asset + "?v=" + digest, html)
            self.assertNotEqual(original, html)

    def test_unexpected_or_double_installed_shell_refuses_without_modification(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            self.fixture(root)
            shell.install_browser_shell(root, self.identity())
            sealed_html = (root / "index.html").read_bytes()
            with self.assertRaisesRegex(ValueError, "already installed"):
                shell.install_browser_shell(root, self.identity())
            self.assertEqual((root / "index.html").read_bytes(), sealed_html)
            for changed in ('<html><body>unknown shell</body></html>',
                            '<head></head><body>' + shell.ENGINE_MARKER * 2 + '</body>'):
                (root / "index.html").write_text(changed)
                with self.assertRaisesRegex(ValueError, "shell changed"):
                    shell.install_browser_shell(root, self.identity())
                self.assertEqual((root / "index.html").read_text(), changed)

    def test_malformed_identity_is_refused_before_assets_or_html_change(self):
        for changed in ({"source_commit": "main"}, {"source_tree": "wrong"},
                        {"profile": "fast"}, {"water_runtime": {"sha256": "missing"}},
                        {"application_inputs_sha256": "c" * 63}, {"has_local_changes": "false"}):
            with self.subTest(changed=changed), tempfile.TemporaryDirectory() as temp:
                root = Path(temp)
                original = self.fixture(root)
                with self.assertRaises(ValueError):
                    shell.install_browser_shell(root, self.identity(**changed))
                self.assertEqual((root / "index.html").read_text(), original)
                self.assertEqual([p.name for p in root.iterdir()], ["index.html"])

    def test_archive_identity_preserves_unknown_tree_and_checkout_status(self):
        public = shell.browser_identity(self.identity(source_tree=None, has_local_changes=None,
            source_identity_kind="snapshot-base-with-local-setup-changes"))
        self.assertIsNone(public["source_tree"])
        self.assertIsNone(public["source_dirty"])
        self.assertEqual(public["native_sha256"], "d" * 64)

    def test_data_cannot_terminate_bootstrap_script(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            self.fixture(root)
            shell.install_browser_shell(root, self.identity(godot="</script><script>unexpected()</script>"))
            html = (root / "index.html").read_text()
            self.assertNotIn("</script><script>unexpected()", html)
            self.assertIn("\\u003c/script>", html)


if __name__ == "__main__":
    unittest.main()
