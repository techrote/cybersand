from __future__ import annotations

import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

from measurement_inputs import InputError, sha256_file
from replay_source_gates import validate_reuse_link


class ReplaySourceGateTests(unittest.TestCase):
    def test_isolated_replay_cli_imports_its_maintained_measurement_module(self):
        script = Path(__file__).with_name("replay_source_gates.py")
        result = subprocess.run([sys.executable, "-I", str(script), "--help"],
                                capture_output=True, text=True, timeout=30)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("frozen_summary", result.stdout)
        self.assertIn("water_summary", result.stdout)

    def test_reuse_link_binds_control_summary_to_current_candidate_and_binary(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            candidate = "a" * 40
            tree = "b" * 40
            binary = "c" * 64
            binding = {
                "schema": "pubpres-native-identical-input-reuse-v1",
                "application": {"source_commit": candidate, "source_tree": tree},
                "original_build": {"source_commit": "d" * 40, "source_tree": "e" * 40},
                "platform": "windows", "binary_sha256": binary,
            }
            binding_path = root / "PUBPRES-NATIVE-INPUT-REUSE.json"
            binding_path.write_text(json.dumps(binding), encoding="utf-8")
            summary_path = root / "SUMMARY.json"
            summary_path.write_text(json.dumps({
                "native": {"native_input_reuse": {"record": binding, "sha256": sha256_file(binding_path)}}
            }), encoding="utf-8")
            result = validate_reuse_link(summary_path, binding_path, candidate=candidate,
                                         candidate_tree=tree, runtime_sha256=binary)
            self.assertEqual(result, binding)

            with self.assertRaises(InputError):
                validate_reuse_link(summary_path, binding_path, candidate="f" * 40,
                                    candidate_tree=tree, runtime_sha256=binary)
            with self.assertRaises(InputError):
                validate_reuse_link(summary_path, binding_path, candidate=candidate,
                                    candidate_tree=tree, runtime_sha256="0" * 64)

            tampered = json.loads(summary_path.read_bytes())
            tampered["native"]["native_input_reuse"]["sha256"] = "1" * 64
            summary_path.write_text(json.dumps(tampered), encoding="utf-8")
            with self.assertRaises(InputError):
                validate_reuse_link(summary_path, binding_path, candidate=candidate,
                                    candidate_tree=tree, runtime_sha256=binary)


if __name__ == "__main__":
    unittest.main()
