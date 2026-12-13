"""Adversarial evidence tests; synthetic receipts never claim app execution."""
from copy import deepcopy
import hashlib
import json
from pathlib import Path
import shutil
import struct
import tempfile
import unittest
from unittest.mock import patch

import app


class ApplicationEvidence(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="synthetic botanical app evidence ")
        self.addCleanup(temporary.cleanup)
        self.directory = Path(temporary.name)
        self.authored = app.fixture(app.ROOT)
        self.candidate = {"source_commit": "a" * 40, "native_sha256": "b" * 64, "platform": "linux",
                          "execution_inputs": {path: "c" * 64 for path in app.SCRIPT_INPUTS.values()}}
        identity = {"source_sha": "a" * 40, "native_sha256": "b" * 64, "expected_native_sha256": "b" * 64,
                    "godot": "4.7-stable (official)", "display": "X11", "os": "Linux",
                    **{key: "c" * 64 for key in app.SCRIPT_INPUTS}}
        def census(population, sand=0):
            counts = [0] * 198; counts[0] = 2048 * 1024 - population - sand
            counts[2] = sand; counts[186] = population
            return {"counts": counts, "extent": [2048, 1024], "megaflora_cells": population}
        def sample(phase, tick, visited=0):
            return {"phase": phase, "tick": tick, "visited_cells": visited, "scheduled_jobs": int(visited > 0),
                    "eligible_cores": int(visited > 0), "moves": 0, "world_generation": 2,
                    "native_ms": .1, "acknowledgement_ms": 1.0}
        samples = [sample("growth", 32768)]
        samples += [sample("mature-before-cut", tick) for tick in range(32769, 33026)]
        samples += [sample("damage-response", tick, 100 if tick == 33026 else 0) for tick in range(33026, 33059)]
        samples += [sample("mature-after-cut", tick) for tick in range(33059, 33316)]
        transitions = [{"scene": name, "previous_generation": previous, "world_generation": generation,
                        "request_serial": generation, "applied_request_serial": generation,
                        "request_applied": True, "native_tick": 0}
                       for name, previous, generation in (("performance-rested-cut", 1, 2),
                                                          ("performance-authored-reopen", 2, 3))]
        performance = {"recipe": self.authored, "natural_shutdown": True, "generation": 2,
                       "seed_census": census(10), "mature_census": census(1000),
                       "recovered_census": census(990), "live_edit_census": census(990, 13),
                       "reopened_census": census(10, 13),
                       "cut_tick": 33025, "response_steps": 33, "local_wake_observed": True,
                       "cut_before_materials": [186] * 10 + [0] * 4598,
                       "cut_erased_materials": [0] * 4608, "cut_recovered_materials": [0] * 4608,
                       "cut_cells": 10, "regrown_cut_cells": 0, "live_edit_tick": 33380,
                       "live_edit_before_materials": [0] * 25, "live_edit_cells": 13}
        frames = []
        for index, (name, generation, tick) in enumerate((
                ("performance-settled", 2, 33025), ("performance-cut", 2, 33025),
                ("performance-recovered", 2, 33315), ("performance-live-edit", 2, 33380),
                ("performance-reopened", 3, 0))):
            # Minimal parser fixture, deliberately not represented as a rendered image.
            raw = b"\x89PNG\r\n\x1a\n" + struct.pack(">I", 13) + b"IHDR" + struct.pack(">II", 800, 600) + bytes(1100)
            (self.directory / (name + ".png")).write_bytes(raw)
            frames.append({"name": name, "file": name + ".png", "sha256": hashlib.sha256(raw).hexdigest(),
                           "width": 800, "height": 600, "publication_witness": {
                               "world_generation": generation, "uploaded_world_generation": generation,
                               "native_tick": tick, "native_revision": 20 + index,
                               "uploaded_revision": 20 + index, "render_serial": index + 1}})
        self.value = {"schema": "cybersand.megaflora-performance.app.v1", "ok": True, "checks": 100,
                      "failures": [], "native_backend": True, "physical_owner_acceptance": False,
                      "disposition": "Draft/HOLD", "source_identity": identity, "performance": performance,
                      "samples": samples, "frames": frames, "authored_transitions": transitions,
                      "play_windows": [{"phase": "growth", "requested_ticks": 32768, "completed_ticks": 32768,
                                        "timeout_seconds": 1800, "elapsed_seconds": 600,
                                        "first_tick": 0, "last_tick": 32768, "frames": 18000}]}

    def validate(self, value=None):
        app.validate(self.directory, self.value if value is None else value, self.candidate, self.authored)

    def test_complete_receipt_retains_zero_cut_plane_regrowth(self):
        self.validate()
        self.assertEqual(self.value["performance"]["regrown_cut_cells"], 0)

    def test_missing_rest_tick_active_rest_or_duplicate_tick_is_refused(self):
        for mutation in ("missing", "active", "duplicate"):
            value = deepcopy(self.value)
            if mutation == "missing": del value["samples"][1]
            elif mutation == "active": value["samples"][1]["visited_cells"] = 1
            else: value["samples"][2]["tick"] = value["samples"][1]["tick"]
            with self.subTest(mutation=mutation), self.assertRaises(ValueError): self.validate(value)

    def test_other_world_other_frame_phase_or_unacknowledged_reopen_is_refused(self):
        for mutation in ("world", "frame", "reopen"):
            value = deepcopy(self.value)
            if mutation == "world": value["samples"][1]["world_generation"] = 3
            elif mutation == "frame": value["frames"][2]["publication_witness"]["native_tick"] -= 1
            else: value["authored_transitions"][1]["request_applied"] = False
            with self.subTest(mutation=mutation), self.assertRaises(ValueError): self.validate(value)

    def test_false_regrowth_unremoved_tissue_and_wrong_census_are_refused(self):
        for mutation in ("regrowth", "erasure", "census"):
            value = deepcopy(self.value)
            if mutation == "regrowth": value["performance"]["regrown_cut_cells"] = 1
            elif mutation == "erasure": value["performance"]["cut_erased_materials"][0] = 186
            else: value["performance"]["reopened_census"]["counts"][186] += 1
            with self.subTest(mutation=mutation), self.assertRaises(ValueError): self.validate(value)

    def test_headless_other_source_and_changed_executed_script_are_refused(self):
        for key, replacement in (("display", "headless"), ("source_sha", "d" * 40),
                                 ("performance_app_sha256", "e" * 64)):
            value = deepcopy(self.value); value["source_identity"][key] = replacement
            with self.subTest(key=key), self.assertRaises(ValueError): self.validate(value)

    def test_same_revision_after_cut_and_truncated_growth_are_refused(self):
        value = deepcopy(self.value)
        value["frames"][1]["publication_witness"]["native_revision"] = 20
        with self.assertRaises(ValueError): self.validate(value)
        value = deepcopy(self.value); value["play_windows"][0]["completed_ticks"] -= 1
        with self.assertRaises(ValueError): self.validate(value)

    def test_nonfinite_or_cross_phase_native_observation_is_refused(self):
        value = deepcopy(self.value); value["samples"][0]["native_ms"] = float("nan")
        with self.assertRaises(ValueError): self.validate(value)
        value = deepcopy(self.value); value["samples"][258]["tick"] += 1
        with self.assertRaises(ValueError): self.validate(value)

    def test_changed_frame_bytes_are_refused(self):
        (self.directory / "performance-cut.png").write_bytes(b"changed")
        with self.assertRaises(ValueError): self.validate()

    def test_material_moves_cannot_be_counted_as_rest(self):
        # Each window can contain no scanned cores yet still expose an invalid
        # movement claim. All three rest predicates must reject it.
        for phase in ("mature-before-cut", "damage-response", "mature-after-cut"):
            value = deepcopy(self.value)
            rows = [row for row in value["samples"] if row["phase"] == phase]
            rows[-1]["moves"] = 1
            with self.subTest(phase=phase), self.assertRaises(ValueError): self.validate(value)

    def test_live_edit_must_change_materials_and_survive_authored_reopen(self):
        for target, amount in (("live_edit_census", 0), ("live_edit_census", 12),
                               ("live_edit_census", 14), ("reopened_census", 0),
                               ("reopened_census", 12), ("reopened_census", 14)):
            value = deepcopy(self.value)
            counts = value["performance"][target]["counts"]
            counts[0] += counts[2] - amount
            counts[2] = amount
            # A balanced, internally valid census must still fail the actual
            # radius-two brush and authored-persistence material delta.
            with self.subTest(target=target, amount=amount), self.assertRaises(ValueError): self.validate(value)
        value = deepcopy(self.value)
        del value["performance"]["live_edit_census"]
        with self.assertRaises(ValueError): self.validate(value)

    def test_live_brush_footprint_and_declared_cell_count_are_required(self):
        for mutation in ("occupied", "truncated", "wrong_count"):
            value = deepcopy(self.value)
            if mutation == "occupied": value["performance"]["live_edit_before_materials"][0] = 2
            elif mutation == "truncated": value["performance"]["live_edit_before_materials"].pop()
            else: value["performance"]["live_edit_cells"] = 1
            with self.subTest(mutation=mutation), self.assertRaises(ValueError): self.validate(value)

    def test_original_recipe_cannot_rebind_its_own_path_or_checksum(self):
        raw = app.custody.git(app.ROOT, "show", self.authored["original_recipe_repository_commit"] +
                              ":" + self.authored["original_recipe_path"])
        location = self.directory / "substituted source" / app.FIXTURE
        location.parent.mkdir(parents=True)
        for mutation in ("path", "checksum"):
            authored = deepcopy(self.authored)
            changed = raw
            if mutation == "path":
                authored["original_recipe_path"] = "different/valid-looking-recipe.rects"
            else:
                rows = [[int(number) for number in line.split()] for line in raw.decode().splitlines() if line.strip()]
                rows[1][0] += 1
                changed = ("\n".join(" ".join(map(str, row)) for row in rows) + "\n").encode()
                authored["rectangles"] = rows[1:]
                authored["original_recipe_sha256"] = hashlib.sha256(changed).hexdigest()
            location.write_text(json.dumps(authored), encoding="utf-8")
            with self.subTest(mutation=mutation), patch.object(app.custody, "git", return_value=changed), \
                    self.assertRaises(ValueError):
                app.fixture(self.directory / "substituted source")

    def test_numeric_observations_require_integers_and_frame_chronology(self):
        for mutation in ("sample_bool", "sample_float", "frame_tick_float", "frame_generation_float",
                         "uploaded_revision_float", "regressed_revision", "regressed_render_serial"):
            value = deepcopy(self.value)
            if mutation == "sample_bool": value["samples"][1]["visited_cells"] = False
            elif mutation == "sample_float": value["samples"][1]["tick"] = float(value["samples"][1]["tick"])
            elif mutation == "frame_tick_float": value["frames"][2]["publication_witness"]["native_tick"] = 33315.0
            elif mutation == "frame_generation_float": value["frames"][2]["publication_witness"]["uploaded_world_generation"] = 2.0
            elif mutation == "uploaded_revision_float": value["frames"][2]["publication_witness"]["uploaded_revision"] = 22.0
            elif mutation == "regressed_revision":
                value["frames"][2]["publication_witness"].update(native_revision=1, uploaded_revision=1)
            else: value["frames"][2]["publication_witness"]["render_serial"] = 1
            with self.subTest(mutation=mutation), self.assertRaises(ValueError): self.validate(value)

    def execution_receipt(self):
        directory = self.directory / "complete execution"
        frames = directory / "frames"
        frames.mkdir(parents=True)
        for row in self.value["frames"]:
            shutil.copy2(self.directory / row["file"], frames / row["file"])
        (frames / "megaflora-performance-app.json").write_text(json.dumps(self.value), encoding="utf-8")
        (directory / "import.log").write_text("Synthetic engine import receipt; no execution claim\n", encoding="utf-8")
        (directory / "app.log").write_text("MEGAFLORA_PERFORMANCE_APP_RESULT " + json.dumps(self.value) + "\n",
                                            encoding="utf-8")
        candidate = {**self.candidate, "source_tree": "f" * 40}
        command = ["/synthetic pinned engine/Godot", "--audio-driver", "Dummy", "--path", str(app.ROOT / "godot")]
        cases = [{"status": "passed", "exit_code": 0, "timeout_seconds": 900,
                  "command": command + ["--headless", "--editor", "--import", "--quit"],
                  "log_sha256": app.custody.sha(directory / "import.log")},
                 {"status": "passed", "exit_code": 0, "timeout_seconds": 3600,
                  "command": command + ["--rendering-method", "gl_compatibility", "--max-fps", "30",
                                          "--script", "res://tests/test_megaflora_performance_app.gd"],
                  "log_sha256": app.custody.sha(directory / "app.log"), "completion": deepcopy(self.value)}]
        report = {"schema": "cybersand.megaflora-performance.app-execution.v1", "status": "passed",
                  "graphical": True, "godot_sha256": "e" * 64, "godot_version": app.custody.VERSION,
                  "physical_owner_acceptance": False, "disposition": "Draft/HOLD",
                  **{key: candidate[key] for key in ("source_commit", "source_tree", "native_sha256", "platform")},
                  "cases": cases, "completion": deepcopy(self.value),
                  "files_sha256": app.botanical.inventory(directory)}
        return directory, candidate, report

    def test_sealed_execution_binds_source_engine_runtime_and_raw_files(self):
        directory, candidate, report = self.execution_receipt()
        path = directory / "execution.json"
        path.write_text(json.dumps(report), encoding="utf-8")
        app.verify_execution(app.ROOT, directory, candidate, "e" * 64)
        for field in ("source_commit", "source_tree", "native_sha256", "godot_sha256"):
            changed = deepcopy(report); changed[field] = "0" * len(report[field])
            path.write_text(json.dumps(changed), encoding="utf-8")
            with self.subTest(field=field), self.assertRaises(ValueError):
                app.verify_execution(app.ROOT, directory, candidate, "e" * 64)
        path.write_text(json.dumps(report), encoding="utf-8")
        (directory / "app.log").write_text("changed original log", encoding="utf-8")
        with self.assertRaises(ValueError): app.verify_execution(app.ROOT, directory, candidate, "e" * 64)

    def test_sealed_execution_rejects_wrong_process_or_completion(self):
        directory, candidate, report = self.execution_receipt()
        for mutation in ("other_script", "headless", "process_completion", "log_digest"):
            changed = deepcopy(report)
            if mutation == "other_script": changed["cases"][1]["command"][-1] = "res://tests/another_app.gd"
            elif mutation == "headless": changed["cases"][1]["command"].append("--headless")
            elif mutation == "process_completion": changed["cases"][1]["completion"]["checks"] += 1
            else: changed["cases"][1]["log_sha256"] = "0" * 64
            (directory / "execution.json").write_text(json.dumps(changed), encoding="utf-8")
            with self.subTest(mutation=mutation), self.assertRaises(ValueError):
                app.verify_execution(app.ROOT, directory, candidate, "e" * 64)


if __name__ == "__main__":
    unittest.main()
