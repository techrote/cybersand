"""Synthetic refusal controls for the original ten-scene execution contract."""
from __future__ import annotations

from copy import deepcopy
from importlib.util import module_from_spec, spec_from_file_location
from pathlib import Path
import re
import sys
import tempfile
import unittest
from unittest.mock import patch

import legacy_app as legacy


def fixture(directory):
    # Reuse the established synthetic framebuffer/native-receipt constructor,
    # with an isolated exact legacy registry. These are not graphical results.
    spec = spec_from_file_location("material_convergence_legacy_fixture",
                                  legacy.ROOT / "tools/megaflora002/test_qualification.py")
    module = module_from_spec(spec)
    with patch.dict(sys.modules, {"qualification": legacy.botanical}):
        spec.loader.exec_module(module)
    return module.fixture(directory)


class LegacySceneGuards(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="legacy-scene-synthetic-")
        self.addCleanup(temporary.cleanup)
        self.directory = Path(temporary.name)
        self.candidate, self.value = fixture(self.directory)

    def validate(self):
        legacy.validate_readback(self.directory, self.value, self.candidate)

    def test_complete_synthetic_contract(self):
        self.validate()
        self.assertEqual(len(legacy.SCENES), 10)
        self.assertEqual(len(legacy.FRAMES), 20)
        self.assertEqual(len(set(legacy.FRAMES)), 20)

    def test_registry_preserves_actual_original_scene_extents(self):
        source = (legacy.ROOT / "godot/scripts/megaflora_starts.gd").read_text()
        rows = re.findall(r'\{"id":"([^"]+)".*?"width":(\d+),"height":(\d+)\}', source, re.S)
        self.assertEqual([(name, (int(width), int(height))) for name, width, height in rows],
                         list(legacy.EXTENTS.items()))
        self.assertEqual(legacy.PROCESS_TIMEOUT, 1800)
        self.assertEqual(sum(legacy.TARGETS.values()), 12288)
        self.assertEqual(set(legacy.TIMEOUTS.values()), {240, 480})

    def test_missing_duplicate_and_unlisted_frames_refused(self):
        complete = deepcopy(self.value)
        for key in ("frames", "comparison_frames"):
            self.value = deepcopy(complete)
            self.value[key].pop()
            with self.assertRaises(ValueError):
                self.validate()
            self.value = deepcopy(complete)
            self.value[key][-1] = deepcopy(self.value[key][0])
            with self.assertRaises(ValueError):
                self.validate()
        self.value = complete
        (self.directory / "unlisted.png").write_bytes((self.directory / (legacy.FRAMES[0] + ".png")).read_bytes())
        with self.assertRaisesRegex(ValueError, "twenty-frame registry"):
            self.validate()

    def test_changed_frame_bytes_and_dimensions_refused(self):
        self.value["frames"][0]["width"] += 1
        with self.assertRaises(ValueError):
            self.validate()
        self.value["frames"][0]["width"] -= 1
        (self.directory / self.value["frames"][0]["file"]).write_bytes(b"changed")
        with self.assertRaises(ValueError):
            self.validate()

    def test_partial_selection_stale_runtime_and_stale_upload_refused(self):
        complete = deepcopy(self.value)
        for key, value in (("selected_scenes", "authoring-only"), ("source_sha", "f" * 40),
                           ("native_sha256", "f" * 64), ("legacy_convergence_app_sha256", "f" * 64)):
            self.value = deepcopy(complete)
            self.value["source_identity"][key] = value
            with self.assertRaises(ValueError):
                self.validate()
        self.value = complete
        self.value["frames"][0]["publication_witness"]["uploaded_world_generation"] += 1
        with self.assertRaises(ValueError):
            self.validate()

    def test_original_targets_watchdogs_and_world_sizes_are_required(self):
        complete = deepcopy(self.value)
        for key in ("last_tick", "target_semantic_ticks"):
            self.value = deepcopy(complete)
            self.value["landscapes"][0][key] -= 1
            with self.assertRaises(ValueError):
                self.validate()
        self.value = deepcopy(complete)
        self.value["workbench_frame_observations"][0]["timeout_seconds"] += 1
        with self.assertRaises(ValueError):
            self.validate()
        self.value = deepcopy(complete)
        self.value["landscapes"][0]["extent"][0] -= 1
        with self.assertRaises(ValueError):
            self.validate()

    def test_execution_receipt_requires_exact_script_and_original_process_bound(self):
        report = {"schema": legacy.SCHEMA, "script": legacy.SCRIPT, "required_frames": list(legacy.FRAMES),
                  "cases": [{}, {"timeout_seconds": 1800,
                      "command": ["godot", "--script", "res://" + legacy.SCRIPT.removeprefix("godot/")]}]}
        with patch.object(legacy.botanical, "verify_execution", return_value=report):
            self.assertEqual(legacy.verify_execution(self.directory, self.candidate, "e" * 64), report)
            report["cases"][1]["timeout_seconds"] = 1801
            with self.assertRaises(ValueError):
                legacy.verify_execution(self.directory, self.candidate, "e" * 64)
            report["cases"][1]["timeout_seconds"] = 1800
            report["cases"][1]["command"][-1] = "res://tests/test_megaflora002_app.gd"
            with self.assertRaises(ValueError):
                legacy.verify_execution(self.directory, self.candidate, "e" * 64)

    def test_abnormal_exit_cannot_be_qualified(self):
        frames = self.directory / "frames"
        frames.mkdir()
        for name in legacy.FRAMES:
            (self.directory / (name + ".png")).rename(frames / (name + ".png"))
        legacy.custody.write(frames / "megaflora-app-readback.json", self.value)
        report = {"schema": legacy.SCHEMA, "status": "passed", "graphical": True,
                  "script": legacy.SCRIPT, "required_frames": list(legacy.FRAMES),
                  **{key: self.candidate[key] for key in ("source_commit", "source_tree", "native_sha256", "platform")},
                  "godot_sha256": "e" * 64, "godot_version": legacy.custody.VERSION,
                  "completion": self.value, "cases": [{"status": "passed", "exit_code": 0},
                  {"status": "passed", "exit_code": 1, "timeout_seconds": 1800,
                   "command": ["godot", "--script", "res://" + legacy.SCRIPT.removeprefix("godot/")]}]}
        report["files_sha256"] = legacy.botanical.inventory(self.directory)
        legacy.custody.write(self.directory / "execution.json", report)
        with self.assertRaisesRegex(ValueError, "actual process"):
            legacy.verify_execution(self.directory, self.candidate, "e" * 64)

    def test_runner_preserves_original_uncapped_playback_and_process_bound(self):
        calls = []
        def boundary(command, log, environment, timeout, *args):
            calls.append(command)
            if "--script" in command:
                self.assertEqual(timeout, 1800)
                self.assertNotIn("--max-fps", command)
                self.assertNotIn("MEGAFLORA_APP_SCENES", environment)
                self.assertEqual(environment["MEGAFLORA_EXPECTED_NATIVE_SHA256"], self.candidate["native_sha256"])
                raise RuntimeError("Synthetic stop before actual graphical execution")
            return {"status": "passed", "exit_code": 0}
        with patch.object(legacy.custody, "verify", return_value=self.candidate), \
                patch.object(legacy.custody, "sha", return_value=self.candidate["native_sha256"]), \
                patch.object(legacy.subprocess, "check_output", return_value=legacy.custody.VERSION), \
                patch.object(legacy.custody, "run_process", side_effect=boundary), \
                patch.dict(legacy.os.environ, {"MEGAFLORA_APP_SCENES": "authoring-only"}):
            with self.assertRaisesRegex(RuntimeError, "Synthetic stop"):
                legacy.execute(self.directory, self.directory, self.directory / "godot", self.directory / "attempt")
        self.assertEqual(len(calls), 2)


if __name__ == "__main__":
    unittest.main()
