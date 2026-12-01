"""Acceptance-gate unit fixtures, not atmospheric runtime or rendering evidence.

These temporary synthetic process/image inputs exercise the actual gates used by
qualify.py and capture.py. They are removed after each test, never published as
Godot specimens or qualification receipts.
"""
from __future__ import annotations

import argparse
from copy import deepcopy
from contextlib import redirect_stdout, redirect_stderr
import io
import json
from pathlib import Path
import random
import shutil
import struct
import subprocess
import tempfile
import unittest
from unittest.mock import patch

from PIL import Image

import capture
import qualify
import stage


class QualificationGates(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="atmosphere-gate-unit-")
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.project = self.root / "project"
        self.script = self.project / "tests/atmosphere_lab/test_clouds.gd"
        self.script.parent.mkdir(parents=True)
        self.script.write_text("# Acceptance-gate fixture only\n", encoding="utf-8")
        self.summary = {"suite": "clouds", "checks": 3, "failures": [], "passed": True}

    def run_log(self, log, code=0, error=None):
        with patch.object(qualify.subprocess, "run", side_effect=error,
                          return_value=subprocess.CompletedProcess([], code, log, "")):
            return qualify.run_case(Path("fixture-engine"), self.project, self.script, self.root, 1, 300)

    def line(self, summary):
        return "ATMOSPHERE_TEST:" + json.dumps(summary) + "\n"

    def test_matching_summary_and_preserved_log(self):
        result = self.run_log(self.line(self.summary))
        self.assertTrue(result["passed"])
        self.assertEqual(result["log_sha256"], stage.sha(self.root / "test_clouds.log"))

    def test_wrong_identity_types_and_missing_fields_refuse(self):
        cases = [{}, [], None]
        for key, values in {"suite": ["wind", None], "checks": [True, 0, 1.0, "3"],
                            "passed": [1, "true", None], "failures": [None, "", [42]]}.items():
            for value in values:
                changed = deepcopy(self.summary)
                changed[key] = value
                cases.append(changed)
        for key in self.summary:
            changed = deepcopy(self.summary)
            del changed[key]
            cases.append(changed)
        for value in cases:
            with self.subTest(summary=value):
                result = self.run_log(self.line(value))
                self.assertFalse(result["passed"])
                self.assertTrue(result["parse_error"])

    def test_malformed_duplicate_nonfinite_and_multiple_markers_refuse(self):
        cases = ["", "ATMOSPHERE_TEST:{broken\n", self.line(self.summary) * 2,
                 'ATMOSPHERE_TEST:{"suite":"clouds","suite":"clouds","checks":1,"passed":true,"failures":[]}\n',
                 self.line({**self.summary, "extra": float("nan")}),
                 'ATMOSPHERE_TEST:{"suite":"clouds","checks":1,"passed":true,"failures":[],"extra":1e999}\n']
        for log in cases:
            with self.subTest(log=log):
                result = self.run_log(log)
                self.assertFalse(result["passed"])
                self.assertTrue(result["parse_error"])

    def test_process_and_semantic_failures_cannot_pass_with_valid_marker(self):
        good = self.line(self.summary)
        cases = [(good, 1, None), ("SCRIPT ERROR: fixture\n" + good, 0, None),
                 (self.line({**self.summary, "passed": False}), 0, None),
                 (self.line({**self.summary, "failures": ["fixture failure"]}), 0, None),
                 ("", 0, subprocess.TimeoutExpired(["fixture"], 1, output=good.encode())),
                 ("", 0, FileNotFoundError("fixture engine is absent"))]
        for log, code, error in cases:
            with self.subTest(code=code, error=str(error), log=log):
                self.assertFalse(self.run_log(log, code, error)["passed"])


class CaptureGates(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.image_temp = tempfile.TemporaryDirectory(prefix="atmosphere-image-unit-")
        cls.valid_png = Path(cls.image_temp.name) / "decoder-control.png"
        pixels = random.Random(17).randbytes(capture.SIZE[0] * capture.SIZE[1] * 3)
        Image.frombytes("RGB", capture.SIZE, pixels).save(cls.valid_png, format="PNG")

    @classmethod
    def tearDownClass(cls):
        cls.image_temp.cleanup()

    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="atmosphere-capture-unit-")
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.image = self.root / "cloud_bank-0.png"
        shutil.copyfile(self.valid_png, self.image)
        self.receipt = {"schema": "atmosphere-graphical-capture-v1", "specimen": "cloud_bank",
                        "tick": 240, "mode": 0, "width": 1440, "height": 900,
                        "engine": capture.EXPECTED_RECEIPT_VERSION, "display": "X11",
                        "adapter": "Synthetic decoder unit fixture", "vendor": "Unit fixture",
                        "physical_owner_acceptance": False,
                        "clouds": {"tick": 240, "native_material_writes": 0, "active_cells": 640},
                        "plumes": {"tick": 240, "native_material_writes": 0, "particle_count": 5,
                                   "capacity": 1024, "source_count": 1, "max_sources": 32}}
        self.disk_receipt = self.root / "cloud_bank-0.json"
        stage.write_json(self.disk_receipt, self.receipt)

    def run_capture(self, receipt=None, log=None, code=0, error=None):
        if log is None:
            value = self.receipt if receipt is None else receipt
            log = "ATMOSPHERE_CAPTURE:" + json.dumps(value) + "\n"
        with patch.object(capture.subprocess, "run", side_effect=error,
                          return_value=subprocess.CompletedProcess([], code, log, "")):
            return capture.run_capture(Path("fixture-engine"), self.root / "project", self.root,
                                       "cloud_bank", 0, 240, 1)

    def test_matching_receipts_and_full_pixel_decode(self):
        result = self.run_capture()
        self.assertTrue(result["passed"], result["validation_error"])
        self.assertTrue(result["decoded_image"]["pixel_decode"])
        self.assertEqual(result["receipt_sha256"], stage.sha(self.disk_receipt))
        self.assertEqual(result["image_sha256"], stage.sha(self.image))

    def test_receipt_identity_types_and_bounds_refuse(self):
        cases = [{}, [], "not an object"]
        for key, values in {
                "schema": ["other"], "specimen": ["calm_day"], "tick": [0, 3600, 240.0],
                "mode": [1, False], "width": [1920], "height": [True],
                "engine": ["4.7.2-stable (official)"], "display": [None, "", "headless", " Headless "],
                "adapter": [""], "vendor": [None], "physical_owner_acceptance": [True, 0],
                "clouds": [{}], "plumes": [None]}.items():
            for value in values:
                cases.append({**self.receipt, key: value})
        for component, key, value in [("clouds", "tick", 237), ("clouds", "active_cells", 2049),
                                      ("clouds", "native_material_writes", 1),
                                      ("plumes", "particle_count", 1025), ("plumes", "capacity", 2049),
                                      ("plumes", "source_count", 33), ("plumes", "max_sources", True)]:
            changed = deepcopy(self.receipt)
            changed[component][key] = value
            cases.append(changed)
        for value in cases:
            with self.subTest(receipt=value):
                result = self.run_capture(receipt=value)
                self.assertFalse(result["passed"])
                self.assertTrue(result["validation_error"])

    def test_missing_mismatched_and_malformed_disk_receipts_refuse(self):
        self.disk_receipt.unlink()
        self.assertFalse(self.run_capture()["passed"])
        stage.write_json(self.disk_receipt, {**self.receipt, "tick": 239})
        self.assertFalse(self.run_capture()["passed"])
        stage.write_json(self.disk_receipt, {**self.receipt, "tick": 240.0})
        self.assertFalse(self.run_capture()["passed"])
        stage.write_json(self.disk_receipt, {**self.receipt, "physical_owner_acceptance": 0})
        self.assertFalse(self.run_capture()["passed"])
        self.disk_receipt.write_text("{broken", encoding="utf-8")
        self.assertFalse(self.run_capture()["passed"])

    def test_malformed_missing_and_duplicate_printed_receipts_refuse(self):
        valid = "ATMOSPHERE_CAPTURE:" + json.dumps(self.receipt) + "\n"
        for log in ("", "ATMOSPHERE_CAPTURE:{broken\n", valid * 2):
            with self.subTest(log=log):
                self.assertFalse(self.run_capture(log=log)["passed"])

    def test_header_only_truncated_corrupt_and_missing_png_refuse(self):
        original = self.valid_png.read_bytes()
        corrupt = bytearray(original)
        corrupt[len(corrupt) // 2] ^= 1
        inputs = [b"\x89PNG\r\n\x1a\n" + bytes(8) + struct.pack(">II", 1440, 900) + bytes(9000),
                  original[:len(original) // 2], bytes(corrupt)]
        for data in inputs:
            with self.subTest(bytes=len(data)):
                self.image.write_bytes(data)
                self.assertFalse(self.run_capture()["passed"])
        self.image.unlink()
        self.assertFalse(self.run_capture()["passed"])

    def test_uniform_wrong_size_and_wrong_format_images_refuse(self):
        Image.new("RGB", capture.SIZE, (20, 30, 40)).save(self.image, format="PNG", compress_level=0)
        self.assertGreater(self.image.stat().st_size, 8192)
        self.assertFalse(self.run_capture()["passed"])
        with Image.open(self.valid_png) as picture:
            picture.resize((1439, 900)).save(self.image, format="PNG")
            self.assertFalse(self.run_capture()["passed"])
            picture.save(self.image, format="JPEG")
            self.assertFalse(self.run_capture()["passed"])

    def test_process_error_or_timeout_cannot_pass_with_valid_frame(self):
        good = "ATMOSPHERE_CAPTURE:" + json.dumps(self.receipt) + "\n"
        self.assertFalse(self.run_capture(code=1)["passed"])
        self.assertFalse(self.run_capture(log="SCRIPT ERROR: fixture\n" + good)["passed"])
        self.assertFalse(self.run_capture(error=subprocess.TimeoutExpired(["fixture"], 1, output=good))["passed"])
        self.assertFalse(self.run_capture(error=FileNotFoundError("fixture engine absent"))["passed"])

    def test_tick_range_and_duplicate_selection_refuse_before_execution(self):
        for value in ("-1", "3601", "10000"):
            with self.subTest(ticks=value), self.assertRaises(argparse.ArgumentTypeError):
                capture.capture_ticks(value)
        self.assertEqual(capture.capture_ticks("0"), 0)
        self.assertEqual(capture.capture_ticks("3600"), 3600)
        with redirect_stderr(io.StringIO()), self.assertRaises(SystemExit) as failure:
            capture.main(["--godot", "fixture", "--output", str(self.root / "unused"),
                          "--specimen", "cloud_bank", "--specimen", "cloud_bank"])
        self.assertEqual(failure.exception.code, 2)
        self.assertFalse((self.root / "unused").exists())


class StageGates(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="atmosphere-stage-unit-")
        self.addCleanup(self.temp.cleanup)
        self.base = Path(self.temp.name)
        self.root = self.base / "source"
        self.source = self.root / "godot/scripts/atmosphere_lab/example.gd"
        for path, content in [(self.source, "extends RefCounted\n"),
                              (self.root / "godot/tests/atmosphere_lab/test_example.gd", "extends SceneTree\n"),
                              (self.root / "godot/scenes/atmosphere_lab.tscn", "[gd_scene format=3]\n"),
                              (self.root / "tools/atmosphere_lab/capture.py", "# gate fixture\n")]:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(content, encoding="utf-8")

    def test_complete_copied_and_harness_hashes(self):
        with patch.object(stage, "_git_state", return_value=("a" * 40, " M fixture")):
            manifest = stage.stage(self.base / "project", self.root)
        self.assertTrue(manifest["source_dirty"])
        self.assertEqual(len(manifest["files"]), 4)
        for path, digest in manifest["files"].items():
            self.assertEqual(stage.sha(self.base / "project" / path), digest)
        self.assertEqual(manifest["harness_inputs"]["tools/atmosphere_lab/capture.py"],
                         stage.sha(self.root / "tools/atmosphere_lab/capture.py"))
        self.assertEqual(manifest["source_inputs"]["godot/scripts/atmosphere_lab/example.gd"], stage.sha(self.source))

    def test_changed_source_without_git_status_change_is_refused(self):
        calls = 0
        def state(_root):
            nonlocal calls
            calls += 1
            if calls == 2:
                self.source.write_text("extends RefCounted\n# Changed during staging\n", encoding="utf-8")
            return "a" * 40, " M already-dirty-file"
        with patch.object(stage, "_git_state", side_effect=state), self.assertRaises(ValueError):
            stage.stage(self.base / "project", self.root)
        self.assertFalse((self.base / "project/source-manifest.json").exists())

    def test_existing_evidence_and_missing_scene_refuse(self):
        destination = self.base / "occupied"
        destination.mkdir()
        existing = destination / "preserve.txt"
        existing.write_text("prior failed evidence", encoding="utf-8")
        with self.assertRaises(ValueError):
            stage.stage(destination, self.root)
        self.assertEqual(existing.read_text(encoding="utf-8"), "prior failed evidence")
        (self.root / "godot/scenes/atmosphere_lab.tscn").unlink()
        with patch.object(stage, "_git_state", return_value=("a" * 40, "")), self.assertRaises(ValueError):
            stage.stage(self.base / "missing", self.root)

    def test_default_qualification_refuses_missing_registered_suites(self):
        # A directory containing only one test must not claim the full campaign.
        output = self.base / "missing-suite-evidence"
        with patch.object(qualify, "runtime_identity", return_value={"version": qualify.EXPECTED_VERSION}), \
             patch.object(qualify, "stage", side_effect=lambda path: stage.stage(path, self.root)), \
             patch.object(stage, "_git_state", return_value=("a" * 40, "")), \
             redirect_stdout(io.StringIO()):
            code = qualify.main(["--godot", "fixture", "--output", str(output)])
        self.assertEqual(code, 1)
        receipt = json.loads((output / "receipt.json").read_text(encoding="utf-8"))
        self.assertFalse(receipt["passed"])
        self.assertIn("Missing required suites", receipt["setup_error"])


if __name__ == "__main__":
    unittest.main(verbosity=2)
