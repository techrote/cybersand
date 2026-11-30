#!/usr/bin/env python3
"""Adversarial successor receipt guards; synthetic fixtures are not runtime evidence."""
from __future__ import annotations
import copy
import hashlib
import json
from pathlib import Path
import struct
import tempfile
import unittest
import qualification as q


class GalleryDeliveryGuards(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.root = Path(self.temporary.name)
        (self.root / "frames").mkdir()
        self.candidate = {"platform": "windows", "source_commit": "a" * 40, "source_tree": "b" * 40,
                          "native_sha256": "c" * 64,
                          "execution_inputs": {"godot/tests/material_renaissance_002_test.gd": "e" * 64}}
        self.value = {"checks": 80, "failures": [], "display": "windows", "native_backend": True,
                      "owner_acceptance": "PENDING", "source_identity": {"native_sha256": "c" * 64},
                      "test_sha256": "e" * 64, "frames": [], "comparison_frames": [],
                      "native_material_witnesses": [
                          {"scene": name, "ordinary_workbench": True, "native_ticks": 1024}
                          for name in q.LABORATORY_SCENES]}
        next(w for w in self.value["native_material_witnesses"] if w["scene"] == "mr002-boundary-atelier")["recipe_readback"] = {
            "160,419": 145, "192,419": 164, "193,419": 0,
            "210,299": 164, "366,299": 164, "139,404": 140}
        for key, suffix in (("frames", ""), ("comparison_frames", "-before")):
            for name in q.LABORATORY_SCENES:
                path = self.root / "frames" / (name + suffix + ".png")
                path.write_bytes(b"\x89PNG\r\n\x1a\n" + struct.pack(">I", 13) + b"IHDR" + struct.pack(">II", 640, 400))
                self.value[key].append({"name": name + suffix, "file": path.name,
                                        "sha256": q.custody.sha(path), "width": 640, "height": 400})
        self.save()

    def tearDown(self):
        self.temporary.cleanup()

    def save(self):
        log = self.root / "gallery.log"
        log.write_text(q.MARKER + " " + json.dumps(self.value) + "\n", encoding="utf-8")
        process = {"status": "passed", "exit_code": 0, "log_sha256": q.custody.sha(log), "completion": self.value}
        q.custody.write(self.root / "gallery.receipt.json", process)
        self.report = {"schema": q.SCHEMA, "status": "passed", "graphical": True,
                       **{k: self.candidate[k] for k in ("platform", "source_commit", "source_tree", "native_sha256")},
                       "candidate_sha256": hashlib.sha256(q.custody.canonical(self.candidate)).hexdigest(),
                       "godot_version": q.custody.VERSION, "godot_sha256": "d" * 64, "process": process,
                       "files_sha256": q.legacy.inventory(self.root)}
        q.custody.write(self.root / "execution.json", self.report)

    def verify(self):
        return q.verify_gallery(self.root, self.candidate, True, "d" * 64)

    def test_complete_synthetic_record_is_structurally_valid(self):
        self.assertEqual(self.verify()["status"], "passed")

    def test_actual_native_owner_required(self):
        self.value["native_backend"] = False; self.save()
        with self.assertRaises(ValueError): self.verify()

    def test_headless_cannot_count_as_graphical(self):
        self.value["display"] = "headless"; self.save()
        with self.assertRaises(ValueError): self.verify()

    def test_owner_acceptance_cannot_be_manufactured(self):
        self.value["owner_acceptance"] = "PASSED"; self.save()
        with self.assertRaises(ValueError): self.verify()

    def test_all_six_scenes_and_ticks_are_required(self):
        original = copy.deepcopy(self.value)
        for witnesses in (original["native_material_witnesses"][:-1],
                          [original["native_material_witnesses"][0]] * 6,
                          [dict(row, native_ticks=1023) for row in original["native_material_witnesses"]]):
            self.value["native_material_witnesses"] = witnesses; self.save()
            with self.assertRaises(ValueError): self.verify()

    def test_both_before_and_after_frames_are_required(self):
        for key in ("frames", "comparison_frames"):
            original = self.value[key]
            self.value[key] = original[:-1]; self.save()
            with self.assertRaises(ValueError): self.verify()
            self.value[key] = original

    def test_same_runtime_and_test_source_are_required(self):
        self.value["source_identity"]["native_sha256"] = "f" * 64; self.save()
        with self.assertRaises(ValueError): self.verify()
        self.value["source_identity"]["native_sha256"] = "c" * 64
        self.value["test_sha256"] = "f" * 64; self.save()
        with self.assertRaises(ValueError): self.verify()

    def test_stale_candidate_and_engine_are_refused(self):
        self.candidate["source_commit"] = "f" * 40
        with self.assertRaises(ValueError): self.verify()
        self.candidate["source_commit"] = "a" * 40
        with self.assertRaises(ValueError): q.verify_gallery(self.root, self.candidate, True, "f" * 64)

    def test_modified_frame_and_unsafe_path_are_refused(self):
        frame = self.value["frames"][0]
        frame["file"] = "../outside.png"; self.save()
        with self.assertRaises(ValueError): self.verify()
        frame["file"] = frame["name"] + ".png"; self.save()
        (self.root / "frames" / frame["file"]).write_bytes(b"changed")
        with self.assertRaises(ValueError): self.verify()

    def test_original_logs_and_receipts_are_sealed(self):
        (self.root / "gallery.log").write_text("substituted successful summary\n")
        with self.assertRaises(ValueError): self.verify()

    def test_reported_failure_is_never_a_pass(self):
        self.value["failures"] = ["failed paint acknowledgement"]; self.save()
        with self.assertRaises(ValueError): self.verify()


if __name__ == "__main__":
    unittest.main()
