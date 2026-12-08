#!/usr/bin/env python3
"""Synthetic adverse custody/readiness controls; no physical or Windows credit."""
import copy
import hashlib
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import owner_adjudication as subject
import owner_batch


class OwnerAdjudicationControls(unittest.TestCase):
    SOURCE = "a" * 40

    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.folder = self.root / "original"
        (self.folder / "execution").mkdir(parents=True)
        self.data = {"complete": True, "ok": True, "expected_source": self.SOURCE,
            "cold_deadline_seconds": 90, "paths": []}
        self.logs = {}
        for label, scene in (("short-workbench", "res://main.tscn"),
                ("spaced-workbench", "res://main.tscn"),
                ("physics-workshop", "res://rapier_synthesis.tscn")):
            phases = [{"phase": phase, "elapsed_msec": stamp, "uploaded_world_generation": 2,
                "snapshot_world_generation": 2, "workbench_installed": True, "pending_apply": False,
                "worker_failed": False, "snapshot_failed": False}
                for phase, stamp in (("first_requested_world_submission", 7000),
                                     ("first_requested_world_return", 32500))]
            self.logs[label] = phases
            self.data["paths"].append({"label": label, "scene": scene, "ok": True,
                "post_integrity": True, "timeout_seconds": 90,
                "process": {"seconds": 45.25, "ok": True, "joined": True, "returncode": 0,
                    "timeout_seconds": 90, "timed_out": False, "wm_close": [{"pid": 22, "message": "WM_CLOSE"}],
                    "ready_report": {"ok": True, "first_requested_world_drawn": True,
                        "first_requested_world_draw_generation": 2, "world_generation": 2,
                        "source": self.SOURCE}}})
        self.save()

    def save(self):
        for row in self.data["paths"]:
            label = row["label"]
            path = self.folder / "execution" / (label + ".log")
            path.write_text("".join("WORKBENCH_LAUNCH_PROGRESS " + json.dumps(phase) + "\n"
                for phase in self.logs[label]), encoding="utf-8")
            row["process"]["log_sha256"] = subject.digest(path)
        (self.folder / "portable-readback.json").write_text(json.dumps(self.data) + "\n", encoding="utf-8")

    def run_adjudication(self):
        return subject.portable(self.folder, self.SOURCE)

    def test_valid_three_routes_retain_original_bytes_and_scope(self):
        before = {str(p.relative_to(self.folder)): p.read_bytes() for p in self.folder.rglob("*") if p.is_file()}
        result = self.run_adjudication()
        after = {str(p.relative_to(self.folder)): p.read_bytes() for p in self.folder.rglob("*") if p.is_file()}
        self.assertEqual(before, after)
        self.assertTrue(result["ok"])
        self.assertFalse(result["physical_acceptance"])
        self.assertEqual(len(result["rows"]), 3)
        self.assertEqual([r["outer_margin_seconds"] for r in result["rows"]], [44.75] * 3)
        self.assertEqual(result["original_receipt_sha256"], subject.digest(self.folder / "portable-readback.json"))

    def test_optimistic_original_late_zero_and_wrong_clocks_are_rejected(self):
        for elapsed in (90.04, 90.0, 900, -1, True, "89.0", None, float("inf"), float("nan")):
            with self.subTest(elapsed=elapsed):
                self.data["paths"][0]["process"]["seconds"] = elapsed
                self.save()
                with self.assertRaises((ValueError, TypeError)):
                    self.run_adjudication()
                self.assertTrue(json.loads((self.folder / "portable-readback.json").read_text())["ok"])

    def test_ui_only_and_missing_duplicate_or_reordered_requested_draws_are_rejected(self):
        original = copy.deepcopy(self.logs["short-workbench"])
        variants = [[], original[:1], [original[1]], original[::-1], original + [original[1]],
            [{**original[0], "phase": "first_render_submission"},
             {**original[1], "phase": "first_render_return"}]]
        for phases in variants:
            with self.subTest(phases=phases):
                self.logs["short-workbench"] = phases
                self.save()
                with self.assertRaises(ValueError):
                    self.run_adjudication()

    def test_generation_health_and_typed_progress_time_are_rejected(self):
        original = copy.deepcopy(self.logs["short-workbench"])
        changes = [("uploaded_world_generation", 3), ("snapshot_world_generation", 1),
            ("uploaded_world_generation", "2"), ("snapshot_world_generation", True),
            ("workbench_installed", False), ("pending_apply", True), ("worker_failed", True),
            ("snapshot_failed", True), ("elapsed_msec", -1), ("elapsed_msec", "32500"),
            ("elapsed_msec", True), ("elapsed_msec", 90000), ("elapsed_msec", float("inf")),
            ("elapsed_msec", float("nan"))]
        for key, value in changes:
            with self.subTest(key=key, value=value):
                self.logs["short-workbench"] = copy.deepcopy(original)
                self.logs["short-workbench"][1][key] = value
                self.save()
                with self.assertRaises((ValueError, TypeError)):
                    self.run_adjudication()

    def test_duplicate_raw_progress_keys_cannot_override_actual_generation(self):
        path = self.folder / "execution/short-workbench.log"
        raw = path.read_text().replace('"uploaded_world_generation": 2',
            '"uploaded_world_generation": 99, "uploaded_world_generation": 2', 1)
        path.write_text(raw)
        self.data["paths"][0]["process"]["log_sha256"] = subject.digest(path)
        (self.folder / "portable-readback.json").write_text(json.dumps(self.data))
        with self.assertRaisesRegex(ValueError, "Duplicate JSON key"):
            self.run_adjudication()

    def test_mismatched_readiness_and_changed_log_custody_are_rejected(self):
        original = copy.deepcopy(self.data["paths"][0]["process"]["ready_report"])
        for key, value in (("first_requested_world_drawn", False), ("first_requested_world_draw_generation", 3),
                ("world_generation", 3), ("source", "b" * 40)):
            with self.subTest(key=key):
                self.data["paths"][0]["process"]["ready_report"] = {**original, key: value}
                self.save()
                with self.assertRaises(ValueError):
                    self.run_adjudication()
        self.data["paths"][0]["process"]["ready_report"] = original
        self.save()
        with (self.folder / "execution/short-workbench.log").open("a") as stream:
            stream.write("changed log\n")
        with self.assertRaisesRegex(ValueError, "log changed"):
            self.run_adjudication()

    def test_original_failure_cannot_be_promoted(self):
        self.data["ok"] = False
        self.save()
        with self.assertRaisesRegex(ValueError, "Original portable readback failed"):
            self.run_adjudication()

    def hardware(self):
        return {"cpu": [{"Name": "Synthetic CPU", "NumberOfCores": 6, "NumberOfLogicalProcessors": 12}],
            "gpu": [{"Name": "Synthetic inventory GPU", "PNPDeviceID": "synthetic", "DriverVersion": "0",
                "CurrentHorizontalResolution": 1920, "CurrentVerticalResolution": 1080}],
            "os": [{"Caption": "Synthetic OS", "Version": "0", "BuildNumber": "0"}],
            "physicalAcceptance": False, "driverCacheColdness": "unverified"}

    def test_hardware_raw_bom_bytes_and_hash_are_returned_without_adapter_inference(self):
        path = self.root / "hardware.json"
        path.write_text(json.dumps(self.hardware()), encoding="utf-8-sig")
        out = self.root / "returned"
        out.mkdir()
        result = subject.retain_hardware(path, out)
        raw = path.read_bytes()
        self.assertEqual((out / result["file"]).read_bytes(), raw)
        self.assertEqual(result["sha256"], hashlib.sha256(raw).hexdigest())
        self.assertEqual(result["bytes"], len(raw))
        self.assertFalse(result["physical_acceptance"])
        self.assertNotIn("selected_adapter", result)
        self.assertIn("hardware-census.json", owner_batch.return_manifest(out))

    def test_hardware_scope_and_capacity_are_enforced(self):
        path = self.root / "hardware.json"
        out = self.root / "returned"
        out.mkdir()
        values = [*({**self.hardware(), key: value} for key, value in
            (("physicalAcceptance", True), ("driverCacheColdness", "cold"), ("private_data", "unexpected"))),
            {**self.hardware(), "gpu": [{"Name": "GPU", "private_data": "unexpected"}]}]
        for value in values:
            path.write_text(json.dumps(value))
            with self.subTest(value=value), self.assertRaises(ValueError):
                subject.retain_hardware(path, out)
        path.write_bytes(b" " * (1024 * 1024 + 1))
        with self.assertRaises(ValueError):
            subject.retain_hardware(path, out)

    def test_hardware_validation_and_retention_use_one_snapshot(self):
        path = self.root / "hardware.json"
        good = json.dumps(self.hardware()).encode()
        path.write_bytes(good)
        out = self.root / "returned"
        out.mkdir()
        original_read_text = Path.read_text
        def mutate_after_text_read(candidate, *args, **kwargs):
            result = original_read_text(candidate, *args, **kwargs)
            if candidate == path:
                path.write_bytes(b'{"unvalidated":"replacement"}')
            return result
        # The old two-read path would parse valid text then copy the replacement.
        # A single byte snapshot never certifies bytes different from its parse.
        with patch.object(Path, "read_text", mutate_after_text_read):
            result = subject.retain_hardware(path, out)
        self.assertEqual((out / result["file"]).read_bytes(), good)

    @unittest.skipIf(os.name == "nt", "Windows symlink privilege is not assumed")
    def test_hardware_symlink_is_refused(self):
        target = self.root / "hardware-original.json"
        target.write_text(json.dumps(self.hardware()))
        link = self.root / "hardware-link.json"
        link.symlink_to(target)
        out = self.root / "returned"
        out.mkdir()
        with self.assertRaises(ValueError):
            subject.retain_hardware(link, out)


if __name__ == "__main__":
    unittest.main()
