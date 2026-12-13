"""The historical build inventory stays exact without exempting newer scopes."""
import hashlib
import json
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

import matched_performance as matched


class MatchedSourceInventoryTests(unittest.TestCase):
    def test_frozen_baseline_contracts_refuse_cross_source_or_runtime_relabelling(self):
        for name, expected in matched.BASELINE_CONTRACTS.items():
            for platform, binary in expected["native_sha256"].items():
                self.assertEqual(matched.verify_baseline_contract(name, expected["source"],
                    expected["tree"], platform, binary), expected)
                for source, tree, runtime in (("0" * 40, expected["tree"], binary),
                        (expected["source"], "0" * 40, binary),
                        (expected["source"], expected["tree"], "0" * 64)):
                    with self.assertRaises(ValueError):
                        matched.verify_baseline_contract(name, source, tree, platform, runtime)
        with self.assertRaises(ValueError):
            matched.verify_baseline_contract("arbitrary", matched.BASELINE, "0" * 40)

    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.scopes = ["native/src", "godot/tests", "tools/objectshard_m5"]
        self.write("native/src/owner.cpp", "int owner = 1;\n")
        self.write("native/bench/probe.cpp", "int probe = 2;\n")
        self.write(matched.APPARATUS, "extends SceneTree\n")
        self.write(matched.CUSTODY_DECLARATION, "SCOPES = " + repr(self.scopes) + "\n")
        self.git("init", "--quiet")
        self.git("config", "user.name", "Source custody fixture")
        self.git("config", "user.email", "source-fixture@example.invalid")
        self.git("add", ".")
        self.git("commit", "--quiet", "-m", "frozen inventory")

    def write(self, path, text):
        destination = self.root / path
        destination.parent.mkdir(parents=True, exist_ok=True)
        destination.write_text(text, encoding="utf-8")

    def git(self, *args):
        return subprocess.check_output(["git", "-C", str(self.root), *args], text=True, stderr=subprocess.PIPE).strip()

    def identity(self):
        return matched.source_state(self.root)

    def test_historical_inventory_uses_its_committed_declaration(self):
        identity = self.identity()
        paths = self.git("ls-files", "--", *self.scopes).splitlines()
        expected = {path: hashlib.sha256((self.root / path).read_bytes().replace(b"\r\n", b"\n")).hexdigest() for path in paths}
        self.assertEqual(identity["inputs"], expected)
        self.assertNotIn("native/bench/probe.cpp", identity["inputs"])
        self.assertIn("native/bench", identity["dirty_and_untracked_guard_scopes"])
        self.assertEqual(identity["inventory_declaration"]["git_blob"],
                         self.git("rev-parse", "HEAD:" + matched.CUSTODY_DECLARATION))

    def test_current_builder_inventory_includes_new_scope(self):
        scopes = self.scopes + ["native/bench"]
        self.write(matched.CUSTODY_DECLARATION, "SCOPES = " + repr(scopes) + "\n")
        self.git("add", matched.CUSTODY_DECLARATION)
        self.git("commit", "--quiet", "-m", "expanded inventory")
        identity = self.identity()
        self.assertIn("native/bench/probe.cpp", identity["inputs"])
        self.assertEqual(identity["inventory_declaration"]["scopes"], scopes)

    def test_historical_extra_scope_tracked_change_is_refused(self):
        self.write("native/bench/probe.cpp", "int probe = 3;\n")
        with self.assertRaises(subprocess.CalledProcessError):
            self.identity()

    def test_historical_extra_scope_untracked_source_is_refused(self):
        self.write("native/bench/untracked.cpp", "int unexpected = 1;\n")
        with self.assertRaisesRegex(ValueError, "Unexpected uncommitted"):
            self.identity()

    def test_working_declaration_cannot_replace_committed_scope(self):
        self.write(matched.CUSTODY_DECLARATION, "SCOPES = ['native/src']\n")
        with self.assertRaises(subprocess.CalledProcessError):
            self.identity()

    def test_nonliteral_or_ambiguous_declaration_is_refused(self):
        for text in ("SCOPES = other_function()\n", "SCOPES = ['native/src']\nSCOPES = ['native/bench']\n"):
            with self.subTest(text=text):
                self.write(matched.CUSTODY_DECLARATION, text)
                self.git("add", matched.CUSTODY_DECLARATION)
                self.git("commit", "--quiet", "-m", "malformed declaration")
                with self.assertRaises((ValueError, TypeError)):
                    self.identity()

    def test_runtime_still_refuses_each_supplement_identity_mismatch(self):
        identity = self.identity()
        native = {"manifest": {"source_commit": identity["source"], "source_tree": identity["tree"]}}
        supplement = {"commit": identity["source"], "tree": identity["tree"], "inputs": identity["inputs"]}
        for field, wrong in (("commit", "0" * 40), ("tree", "0" * 40), ("inputs", {})):
            with self.subTest(field=field):
                altered = {**supplement, field: wrong}
                self.write("m5-source-inputs.json", json.dumps(altered))
                with patch.object(matched.campaign.native_runtime, "verify", return_value=native):
                    with self.assertRaisesRegex(ValueError, "Complete compiled M5 input inventory differs"):
                        matched.runtime(self.root, self.root / "native-candidate.json", "linux", self.root / "godot", identity)


if __name__ == "__main__":
    unittest.main()
