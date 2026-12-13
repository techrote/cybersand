"""Independent missing/changed-input checks for installed qualification custody."""
import copy
import hashlib
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import package_identity as p


def sha(data):
    return hashlib.sha256(data).hexdigest()


class InstalledIdentityTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="installed workbench ")
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.identity = {"schema": "art-workbench-final-evaluator-v1", "programme": p.PROGRAMME,
                         "source_commit": "a" * 40, "source_tree": "b" * 40,
                         "status": "Draft/HOLD", "automatic_model_requests": False,
                         "files_sha256": {}, "source_files_sha256": {}, "committed_runtime_pointers": {}}
        self.put("native/src/input.cpp", b"const int value = 1;\n", source=True)
        self.put("Godot_v4.7-stable_win64_console.exe", b"fixture engine")
        for index, name in enumerate(p.RUNTIME_MANIFESTS):
            artifact = "godot/addons/fixture/runtime" + str(index) + ".dll"
            payload = b"distinct retained runtime " + bytes([index])
            self.put(artifact, payload)
            manifest = {"artifact": artifact, "sha256": sha(payload), "size": len(payload),
                        "source_commit": "c" * 40,
                        "source_inputs": {"native/src/input.cpp": self.identity["source_files_sha256"]["native/src/input.cpp"]}}
            self.put(name, json.dumps(manifest).encode(), source=True)
            pointer = f"version https://git-lfs.github.com/spec/v1\noid sha256:{sha(payload)}\nsize {len(payload)}\n"
            self.identity["committed_runtime_pointers"][artifact] = {
                "pointer_utf8": pointer, "pointer_sha256": sha(pointer.encode()),
                "oid_sha256": sha(payload), "size": len(payload)}
        self.seal()

    def put(self, name, data, source=False):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
        self.identity["files_sha256"][name] = sha(data)
        if source:
            self.identity["source_files_sha256"][name] = sha(data)

    def seal(self):
        (self.root / p.MANIFEST).write_text(json.dumps(self.identity))

    def test_complete_installation_requires_no_git_or_external_process(self):
        with patch("subprocess.check_output", side_effect=AssertionError("No checkout is available")):
            self.assertEqual(p.source_identity(self.root), {"source_commit": "a" * 40, "source_tree": "b" * 40})
            records = p.runtime(self.root)
            self.assertEqual(len(records), 2)
            self.assertTrue(all(row["unchanged_source_inputs"] == 1 for row in records.values()))
            p.engine_identity(self.root, self.root / "Godot_v4.7-stable_win64_console.exe")

    def test_changed_same_size_payload_is_refused(self):
        path = self.root / next(iter(self.identity["committed_runtime_pointers"]))
        path.write_bytes(b"x" * path.stat().st_size)
        with self.assertRaisesRegex(ValueError, "Packaged file changed"):
            p.runtime(self.root)

    def test_missing_runtime_source_is_refused(self):
        (self.root / "native/src/input.cpp").unlink()
        with self.assertRaisesRegex(ValueError, "Packaged file changed"):
            p.runtime(self.root)

    def test_resealed_different_input_does_not_relabel_retained_runtime(self):
        self.put("native/src/input.cpp", b"const int value = 2;\n", source=True)
        self.seal()
        with self.assertRaisesRegex(ValueError, "Retained runtime input changed"):
            p.runtime(self.root)

    def test_pointer_must_bind_both_bytes_and_size(self):
        original = copy.deepcopy(self.identity)
        artifact = next(iter(self.identity["committed_runtime_pointers"]))
        for field, value in (("oid_sha256", "0" * 64), ("size", 1), ("pointer_sha256", "0" * 64)):
            self.identity = copy.deepcopy(original)
            self.identity["committed_runtime_pointers"][artifact][field] = value
            self.seal()
            with self.subTest(field=field), self.assertRaisesRegex(ValueError, "committed LFS pointer"):
                p.runtime(self.root)

    def test_runtime_input_cannot_be_removed_from_committed_inventory(self):
        del self.identity["source_files_sha256"]["native/src/input.cpp"]
        self.seal()
        with self.assertRaisesRegex(ValueError, "lacks committed custody"):
            p.runtime(self.root)

    def test_foreign_programme_and_nonpackage_engine_are_refused(self):
        self.identity["programme"] = "different evaluator"
        self.seal()
        with self.assertRaisesRegex(ValueError, "production Workbench"):
            p.source_identity(self.root)
        self.identity["programme"] = p.PROGRAMME
        self.seal()
        with self.assertRaisesRegex(ValueError, "shipped engine"):
            p.engine_identity(self.root, self.root.parent / "unrelated.exe")

    def test_inventory_rejects_escaping_and_noncanonical_paths(self):
        for name in ("../outside", "/absolute", "C:/elsewhere", "native\\input.cpp", "native//input.cpp"):
            with self.subTest(name=name), self.assertRaisesRegex(ValueError, "inventory path"):
                p.declared_path(self.root, name)


if __name__ == "__main__":
    unittest.main()
