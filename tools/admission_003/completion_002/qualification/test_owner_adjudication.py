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


class PhysicalConfigurationControls(unittest.TestCase):
    """Synthetic sealed observations; never physical hardware acceptance."""
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.directory = self.root / "owner-main1080"
        (self.directory / "main1080").mkdir(parents=True)
        self.packet = {"source": "a" * 40, "tree": "b" * 40,
            "native_sha256": "c" * 64, "rapier_sha256": "d" * 64,
            "engine": {"version": "4.7.stable.official.5b4e0cb0f", "runtime_sha256": "e" * 64,
                       "console_sha256": "f" * 64, "archive_sha512": "1" * 128},
            "required_physical_configuration": copy.deepcopy(subject.OWNER_CONFIGURATION)}
        self.hardware = {"cpu": [{"Name": "AMD Ryzen 5 5600X 6-Core Processor",
                                 "NumberOfCores": 6, "NumberOfLogicalProcessors": 12}],
            "gpu": [{"Name": "NVIDIA TITAN RTX", "PNPDeviceID": "synthetic inventory identity",
                     "DriverVersion": "synthetic driver", "CurrentHorizontalResolution": 1920,
                     "CurrentVerticalResolution": 1080}],
            "os": [{"Caption": "Microsoft Windows 11 Pro", "Version": "10.0.synthetic",
                    "BuildNumber": "synthetic build"}],
            "physicalAcceptance": False, "driverCacheColdness": "unverified"}
        self.frames = {"schema": "cybersand.admission003.owner-main1080.v1", "passed": True,
            "failures": [], "source_revision": self.packet["source"], "display": "Windows",
            "driver": "opengl3_angle", "window_size": [1920, 1080], "vsync_mode": 1,
            "vendor": "Google Inc. (NVIDIA)",
            "adapter": "ANGLE (NVIDIA, NVIDIA TITAN RTX, Direct3D11 vs_5_0 ps_5_0, D3D11)"}
        self.header = "OpenGL API OpenGL ES 3.0 (ANGLE synthetic) - Compatibility - Using Device: " + self.frames["vendor"] + " - " + self.frames["adapter"]
        self.process = {"name": "admission003_owner_main1080", "status": "passed", "natural_completion": True,
            "returncode": 0, "timeout_seconds": 1200, "timeout_kind": None, "seconds": 150,
            "log": "admission003_owner_main1080.log"}
        self.report = {"schema": "cybersand.admission003.owner-main1080-execution.v1", "status": "passed",
            "source_commit": self.packet["source"], "source_tree": self.packet["tree"], "errors": [],
            "source_drift": [], "physical_acceptance": False,
            "runtime": {"cybersand_runtime": {"sha256": self.packet["native_sha256"]},
                        "rapier_runtime": {"sha256": self.packet["rapier_sha256"]}},
            "godot_identity": copy.deepcopy(self.packet["engine"]),
            "cases": [{"directory": "main1080", "receipt": self.process}]}
        self.save()

    def save(self):
        census = self.root / "hardware-census.json"
        census.write_text(json.dumps(self.hardware), encoding="utf-8-sig")
        self.census_receipt = {"sha256": subject.digest(census), "bytes": census.stat().st_size}
        log = self.directory / "main1080/admission003_owner_main1080.log"
        log.write_text(self.header + "\n")
        self.process["log_sha256"] = subject.digest(log)
        frames = self.directory / "main1080/foundation-main-frames.json"
        frames.write_text(json.dumps(self.frames))
        self.report.update(raw_frames_sha256=subject.digest(frames), adapter=self.frames["adapter"],
                           vsync_mode=self.frames["vsync_mode"])
        (self.directory / "owner-main1080-execution.json").write_text(json.dumps(self.report))

    def run_adjudication(self):
        return subject.physical_configuration(self.directory, self.root / "hardware-census.json",
                                              self.census_receipt, self.packet)

    def test_joined_machine_and_engine_identity_preserves_all_original_bytes(self):
        before = {str(path): path.read_bytes() for path in self.root.rglob("*") if path.is_file()}
        result = self.run_adjudication()
        self.assertEqual(before, {str(path): path.read_bytes() for path in self.root.rglob("*") if path.is_file()})
        self.assertTrue(result["ok"] and result["physical_identity_verified"])
        self.assertFalse(result["physical_acceptance"])
        self.assertFalse(result["uncapped_rendering_verified"])
        self.assertFalse(result["reliable_60_fps_verified"])
        self.assertEqual(result["global_driver_cache_coldness"], "unverified")
        self.assertEqual(result["vsync_mode"], 1)

    def test_different_or_incomplete_machine_configuration_requires_review(self):
        original = copy.deepcopy(self.hardware)
        for section, key, value in (("cpu", "Name", "AMD Ryzen 9 5950X"),
                ("cpu", "NumberOfCores", 8), ("cpu", "NumberOfLogicalProcessors", True),
                ("os", "Caption", "Microsoft Windows 10 Pro"),
                ("gpu", "Name", "Microsoft Basic Render Driver"),
                ("gpu", "CurrentHorizontalResolution", 2560), ("gpu", "DriverVersion", "")):
            with self.subTest(section=section, key=key):
                self.hardware = copy.deepcopy(original)
                self.hardware[section][0][key] = value
                self.save()
                with self.assertRaises(ValueError): self.run_adjudication()

    def test_cim_titan_alone_cannot_qualify_the_engine_adapter(self):
        self.frames["adapter"] = "ANGLE (Microsoft, Microsoft Basic Render Driver, D3D11)"
        self.save()
        with self.assertRaisesRegex(ValueError, "different or software adapter"):
            self.run_adjudication()

    def test_actual_backend_and_compatibility_header_are_required(self):
        original = self.header
        for header in ("", original.replace("Compatibility", "Forward+"),
                original.replace("Direct3D11", "Vulkan").replace("D3D11", "Vulkan"), original + "\n" + original):
            with self.subTest(header=header):
                self.header = header
                self.save()
                with self.assertRaisesRegex(ValueError, "adapter header"):
                    self.run_adjudication()

    def test_wrong_source_or_runtime_cannot_join_physical_evidence(self):
        original = copy.deepcopy(self.report)
        for change in ("source", "runtime", "engine"):
            with self.subTest(change=change):
                self.report = copy.deepcopy(original)
                if change == "source": self.report["source_tree"] = "0" * 40
                if change == "runtime": self.report["runtime"]["rapier_runtime"]["sha256"] = "0" * 64
                if change == "engine": self.report["godot_identity"]["console_sha256"] = "0" * 64
                self.save()
                with self.assertRaises(ValueError): self.run_adjudication()

    def test_late_or_non_natural_process_is_not_hardware_acceptance(self):
        original = copy.deepcopy(self.process)
        for key, value in (("natural_completion", False), ("seconds", 1200.01),
                ("timeout_seconds", 1300), ("returncode", 1), ("status", "failed")):
            with self.subTest(key=key):
                self.process.clear()
                self.process.update(original)
                self.process[key] = value
                self.save()
                with self.assertRaisesRegex(ValueError, "naturally complete"):
                    self.run_adjudication()

    def test_changed_raw_log_frames_or_hardware_are_refused(self):
        for path in (self.root / "hardware-census.json",
                self.directory / "main1080/foundation-main-frames.json",
                self.directory / "main1080/admission003_owner_main1080.log"):
            with self.subTest(path=path):
                self.save()
                path.write_bytes(path.read_bytes() + b" ")
                with self.assertRaisesRegex(ValueError, "changed"):
                    self.run_adjudication()


if __name__ == "__main__":
    unittest.main()
