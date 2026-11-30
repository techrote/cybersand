#!/usr/bin/env python3
"""Adversarial evidence guards; synthetic records are never runtime evidence."""
from __future__ import annotations
import copy
import hashlib
import json
from pathlib import Path
import struct
import tempfile
import unittest
import qualification as q


class DeliveryGuards(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        self.candidate = {"platform": "windows", "source_commit": "a" * 40,
                          "source_tree": "b" * 40, "native_sha256": "c" * 64}
        frames = []
        (self.root / "frames").mkdir()
        for name in q.SCENES:
            path = self.root / "frames" / (name + ".png")
            path.write_bytes(b"\x89PNG\r\n\x1a\n" + struct.pack(">I", 13) + b"IHDR" + struct.pack(">II", 640, 400))
            frames.append({"name": name, "file": path.name, "sha256": q.custody.sha(path), "width": 640, "height": 400})
        self.completion = {"checks": 12, "failures": 0, "display": "windows", "native_backend": True, "frames": frames}
        rows = []
        for name in ("import", "material_renaissance_test"):
            log = self.root / (name + ".log")
            log.write_text("synthetic import\n" if name == "import" else q.MARKER + " " + json.dumps(self.completion) + "\n")
            receipt = {"status": "passed", "exit_code": 0, "log_sha256": q.custody.sha(log)}
            if name != "import":
                receipt["completion"] = self.completion
            q.custody.write(self.root / (name + ".receipt.json"), receipt)
            rows.append({"name": name, **receipt})
        self.report = {"schema": q.SCHEMA, "status": "passed", "graphical": True,
            **self.candidate, "candidate_sha256": hashlib.sha256(q.custody.canonical(self.candidate)).hexdigest(),
            "godot_version": q.custody.VERSION, "godot_sha256": "d" * 64, "cases": rows}
        self.save_report()

    def tearDown(self):
        self.tmp.cleanup()

    def save_report(self):
        self.report["files_sha256"] = q.inventory(self.root)
        q.custody.write(self.root / "execution.json", self.report)

    def test_complete_synthetic_record_is_structurally_valid(self):
        self.assertEqual(q.verify_execution(self.root, self.candidate, True, "d" * 64)["status"], "passed")

    def test_stale_source_is_refused(self):
        self.candidate["source_commit"] = "f" * 40
        with self.assertRaises(ValueError): q.verify_execution(self.root, self.candidate, True)

    def test_changed_frame_is_refused(self):
        (self.root / "frames" / (q.SCENES[0] + ".png")).write_bytes(b"changed")
        with self.assertRaises(ValueError): q.verify_execution(self.root, self.candidate, True)

    def test_headless_cannot_count_as_graphical(self):
        value = copy.deepcopy(self.completion); value["display"] = "headless"
        with self.assertRaises(ValueError): q.verify_completion(self.root, value, True)

    def test_fallback_cannot_count_as_native(self):
        value = copy.deepcopy(self.completion); value["native_backend"] = False
        with self.assertRaises(ValueError): q.verify_completion(self.root, value, False)

    def test_missing_duplicate_or_renamed_scene_refused(self):
        for frames in (self.completion["frames"][:-1], [self.completion["frames"][0]] * 4):
            value = copy.deepcopy(self.completion); value["frames"] = frames
            with self.assertRaises(ValueError): q.verify_completion(self.root, value, True)

    def test_unsafe_frame_path_refused(self):
        value = copy.deepcopy(self.completion); value["frames"][0]["file"] = "../frame.png"
        with self.assertRaises(ValueError): q.verify_completion(self.root, value, True)

    def test_false_dimensions_refused(self):
        value = copy.deepcopy(self.completion); value["frames"][0]["width"] = 1920
        with self.assertRaises(ValueError): q.verify_completion(self.root, value, True)

    def test_incomplete_process_set_refused(self):
        self.report["cases"] = self.report["cases"][:1]; self.save_report()
        with self.assertRaises(ValueError): q.verify_execution(self.root, self.candidate, True)

    def test_receipt_disagreement_refused_even_with_new_inventory(self):
        p = self.root / "import.receipt.json"
        receipt = json.loads(p.read_text()); receipt["exit_code"] = 1
        q.custody.write(p, receipt); self.save_report()
        with self.assertRaises(ValueError): q.verify_execution(self.root, self.candidate, True)

    def test_engine_digest_is_bound(self):
        with self.assertRaises(ValueError): q.verify_execution(self.root, self.candidate, True, "e" * 64)

    def test_unsafe_inventory_refused(self):
        with self.assertRaises(ValueError): q.verify_inventory(self.root, {"../outside": "0" * 64})


if __name__ == "__main__":
    unittest.main()
