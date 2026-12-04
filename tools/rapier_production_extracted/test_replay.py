import json
import copy
import tempfile
import unittest
import zipfile
from pathlib import Path
import replay
import pin_current

class Guards(unittest.TestCase):
    def test_current_delivery_keeps_exact_run_attempt_and_source(self):
        source, digest = "a" * 40, "b" * 64
        row = {"id": 7, "name": "rapier-production-windows-evaluator-8-2", "expired": False,
               "digest": "sha256:" + digest, "size_in_bytes": 123,
               "workflow_run": {"id": 8, "head_sha": source}}
        pin_current.check_metadata(row, source, 8, 2, 7, digest)
        for key, value in (("id", 9), ("name", "rapier-production-windows-evaluator-8-1"),
                           ("expired", True), ("digest", "sha256:" + "c" * 64),
                           ("size_in_bytes", 0), ("workflow_run", {"id": 8, "head_sha": "c" * 40}),
                           ("workflow_run", {"id": 9, "head_sha": source})):
            wrong = copy.deepcopy(row); wrong[key] = value
            with self.subTest(key=key, value=value), self.assertRaises(ValueError):
                pin_current.check_metadata(wrong, source, 8, 2, 7, digest)

    def test_exact_script_and_scene_invocations(self):
        self.assertEqual(replay.entry_arguments("test_owned.gd", True),
                         ["--script", "res://tests/test_owned.gd", "--", "--rapier-production-owned"])
        self.assertEqual(replay.entry_arguments("rapier_collision_bench.tscn", True),
                         ["res://rapier_collision_bench.tscn", "--quit-after", "6", "--", "--rapier-production-owned"])
        self.assertEqual(replay.entry_arguments("test_owned.gd", False), ["--script", "res://tests/test_owned.gd"])
        self.assertEqual(replay.entry_arguments("benchmark_object_shard_owned.gd", False),
                         ["--script", "res://tests/benchmark_object_shard_owned.gd"])
        self.assertEqual(replay.entry_arguments("test_workbench_mechanical_material.gd", False),
                         ["--script", "res://tests/test_workbench_mechanical_material.gd", "--", "--cumulative-materials"])
        for entry in ("res://main.tscn", "../main.tscn", "main.gd", "test_one.gd --quit", "scene.tscn/other", "scene\\name.tscn"):
            with self.subTest(entry=entry), self.assertRaises(ValueError):
                replay.entry_arguments(entry, True)
        with self.assertRaises(ValueError):
            replay.entry_arguments("test_owned.gd", 1)

    def test_cumulative_profile_cannot_select_prior_programme_artifact(self):
        source, digest = "a" * 40, "b" * 64
        row = {"id": 7, "name": "cumulative-mechanical-windows-evaluator-8-2", "expired": False,
               "digest": "sha256:" + digest, "size_in_bytes": 123,
               "workflow_run": {"id": 8, "head_sha": source}}
        prefix = pin_current.PROFILES["cumulative-mechanical"][2]
        pin_current.check_metadata(row, source, 8, 2, 7, digest, prefix)
        row["name"] = "rapier-production-windows-evaluator-8-2"
        with self.assertRaises(ValueError):
            pin_current.check_metadata(row, source, 8, 2, 7, digest, prefix)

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
